# TurnPair

A small MoonBit tool for checking whether a timing target holds in both execution orders. The input columns are id, order, first duration and second duration. With a limit of 20, the candidate must take at most 20% of baseline time. Each order needs at least three pairs and a strict majority within budget.

Run ./verify.ps1 with the MoonBit toolchain and Node.js on PATH. Then try node cli.mjs 20 examples/crossover.csv or open the rebuilt TurnPair.html. The disagreement in this synthetic example is expected.

This initial snapshot preserves a local AI-assisted prototype. It includes the existing parser, decision rule, CLI, offline UI and tests. The two fixtures are synthetic. Project code is MIT licensed. The generated page includes the MoonBit standard library and its notices in third_party.
