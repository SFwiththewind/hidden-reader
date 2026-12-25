#!/bin/bash
# 运行核心引擎测试（自带的极简测试 runner，不依赖 XCTest）
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -swift-version 5 Sources/Core/*.swift Tests/main.swift Tests/CoreTests.swift -o build/core-tests
./build/core-tests
