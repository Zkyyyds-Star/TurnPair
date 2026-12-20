# TurnPair

[![Verify TurnPair](https://github.com/Zkyyyds-Star/TurnPair/actions/workflows/verify.yml/badge.svg)](https://github.com/Zkyyyds-Star/TurnPair/actions/workflows/verify.yml) · [English guide](docs/quickstart.md) · [下载离线演示](https://raw.githubusercontent.com/Zkyyyds-Star/TurnPair/main/TurnPair.html) · [MIT](LICENSE)

**换一个运行顺序，优化还达标吗？** TurnPair 用 MoonBit 分析成对的性能记录。它分别检查原版 A 先运行和候选版 B 先运行的情况，标出会被汇总数据掩盖的问题，并保留每轮耗时。

## 一分钟复现

将 [TurnPair.html](TurnPair.html) 保存到本机后用现代浏览器打开。页面内含编译后的 MoonBit 引擎和示例，无需服务器。数据在本机处理。

1. 选择「相同耗时，换顺序」，上限保持为 20%。A 每轮耗时 180，B 需要在 36 以内完成。
2. 切换两个场景。它们的每轮 A、B 耗时完全相同，第 2、3 轮交换了先跑的版本。
3. 展开「逐轮检查」，找到超限编号。试着把上限改成 22%，点「分析配对记录」，两组都能通过。
4. 点「在本机跑一次」，用两种查找算法重新采样。可以把本次输入和全部 JSON 分别保存下来。

| 模拟场景 | 合并达标 | A 先跑 | B 先跑 | 当前结论 | 两组都能通过的最小整数上限 |
| --- | --- | --- | --- | --- | --- |
| clean | 4/6 | 3/3 | 1/3 | split | 22% |
| incremental | 4/6 | 2/3 | 2/3 | pass | 19% |

这两组是刻意设计的[对照数据](examples/orders.csv)，用于检验决策规则。场景名称只是标签。真实计时见[可重跑的查找实验](docs/experiment.md)。

## 从源码运行

安装 [MoonBit](https://www.moonbitlang.com/download/) 和 Node.js 24。在仓库根目录运行以下命令，无需安装 npm 依赖。

```sh
node verify.mjs
node cli.mjs 20 examples/stable.csv
moon run cmd/demo
```

第一条命令执行格式检查、双目标检查与测试、构建、网页打包、命令行验证、真实采样、参考算法交叉验证和本地模块打包。第一次构建完成后即可直接运行命令行。

```sh
node cli.mjs 20 examples/orders.csv --summary --require clean --require incremental
node cli.mjs 100 examples/lookup.csv --summary --require front --require wide
moon run cmd/sample --target js --release | node cli.mjs 100 - --summary
```

前两条示例有意保留未通过的场景，**预期退出码为 1**。最后一条使用本机新数据，结果随环境变化。

| 用法 | 行为 |
| --- | --- |
| `node cli.mjs 20 file.csv` | 标准输出写入 JSON。用 `-` 从标准输入读取 |
| `--summary` | 输出适合终端查看的分组计数、超限编号和敏感轮次 |
| `--require NAME` | 可多次指定。要求出现指定场景，防止测试漏跑。单场景名为 `default` |
| 退出码 | 0 全部通过。1 未达标、顺序分歧、缺样或缺少指定场景。2 参数、读文件、编码或格式有误 |

`--require` 模式下以退出码或 `gate_passed` 判断最终结果。`all_passed` 只表示实际读取到的场景是否全通过。

## 输入和判定

```csv
scenario,id,order,first,second
build,1,AB,180,30
build,2,BA,42,180
```

- 按实际执行先后填写耗时，第二行记录的 B 耗时为 42。多场景需要上面的五列表头。单场景去掉第一列，四列表头可省略。
- 使用 UTF-8。支持 BOM、CRLF、双引号字段和成对双引号转义，字段两端空白会去除。每条记录占一行。同一场景内编号必须唯一。用同一单位的 1 至 2147483647 整数计时。
- 目标是 B 占 A 的最大百分比，取 1 到 100 的整数。以 64 位整数判断 `100 × B ≤ 上限 × A`，等于阈值也达标。上限 20 表示至少节省 80% 耗时。
- 每种顺序至少 3 对，缺样返回 `insufficient`。达标数严格过半才算该组通过。两组均通过返回 `pass`，均未通过返回 `miss`，仅一组通过返回 `split`。不同场景独立判断。
- 上中位数取 B/A 升序排列的第 `floor(n/2)+1` 个实测值。比值使用交叉相乘比较，相等时按编号排序。`min_limit` 是能达标的最小整数上限，样本不足或超过 100% 时省略。
- `miss_ids` 记录超限轮次。`critical_ids` 列出单独移除后会改变该组多数结论且仍有足够样本的轮次。`pooled_masks_failure` 表示样本充足、合并严格过半，但分组未通过。

顺序分歧可能与缓存、预热、降频或负载有关。这个筛查规则不能识别原因或推断统计显著性。请预先确定目标，保留所有原始数据，遇到敏感轮次时增加复测。不要依据报告挑选或删除观测。

## MoonBit 接口

在同一模块中可参照 [cmd/demo](cmd/demo) 导入 `Zkyyyds-Star/turnpair`。对外接口见 [pkg.generated.mbti](pkg.generated.mbti)。

```moonbit
fn main {
  let csv = "r1,AB,180,30\nr2,BA,42,180"
  match @turnpair.assess(csv, 20) {
    Ok(report) => println(report.verdict) // insufficient
    Err(message) => println(message)
  }
}
```

- `assess` 返回单场景报告，`assess_suite` 同时接受四列和五列。`analyze` 提供网页和 CLI 公用的 JSON 接口。
- [sampler](sampler/sample.mbt) 接受两个确定性的无参函数。在 AB、BA 预热时核对结果，每次计时后再次比较输出。发现不一致即中止并给出轮次，避免把算错的实现评为更快。调用示例见 [lookup](lookup/record.mbt)。

## 适用范围和来源

可直接导入外部构建、测试或算法的计时记录。若需要完整的基准实验框架，[mare_mark](https://mooncakes.io/docs/Luna-Flow/mare_mark@0.4.2) 提供平衡调度、配对统计和区间估计，[moonbench](https://mooncakes.io/docs/Han-Wentao/moonbench@0.3.0) 提供基线比较。TurnPair 的具体用途是从带先后顺序的现成记录核对达标结论，并将冲突定位到轮次。这些项目用于功能对照，未移植其代码。

项目代码采用 MIT。编译后的网页包含 MoonBit 标准库，随附其 [Apache-2.0 许可](third_party/moonbit-core-LICENSE)及[声明](third_party/moonbit-core-NOTICE)。项目使用 Codex 辅助实现、测试、文档和界面制作。开发起点、数据来源和可复核的验证步骤见[实验记录](docs/experiment.md)。
