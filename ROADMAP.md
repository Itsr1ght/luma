# LUMA Roadmap

**Native WebGPU Shader Compiler Written in Zig**

LUMA aims to provide a native WGSL compiler with SPIR-V and GLSL output backends, built entirely in Zig.

## Phase 1 — Project Foundation

- [x] Initialize Zig project structure.
- [x] Set up build system.
- [x] Implement source management.
- [ ] Implement diagnostic and error reporting.
- [ ] Define compiler configuration and public API.

## Phase 2 — WGSL Frontend

- [ ] Implement WGSL lexer.
- [ ] Define token types and source locations.
- [ ] Implement WGSL parser.
- [ ] Build Abstract Syntax Tree (AST).
- [ ] Support declarations, expressions and statements.
- [ ] Add parser error recovery.

## Phase 3 — Semantic Analysis

- [ ] Implement type system.
- [ ] Implement scope and symbol resolution.
- [ ] Add type checking.
- [ ] Validate function declarations and calls.
- [ ] Validate shader entry points.
- [ ] Validate resource bindings and shader stages.

## Phase 4 — LUMA Intermediate Representation

- [ ] Design typed intermediate representation (IR).
- [ ] Implement module, function and basic block structures.
- [ ] Implement instruction and value representation.
- [ ] Lower AST into IR.
- [ ] Implement IR validation.
- [ ] Support control flow and resource declarations.

## Phase 5 — GLSL Backend

- [ ] Implement GLSL code generation.
- [ ] Add type and instruction translation.
- [ ] Support vertex shaders.
- [ ] Support fragment shaders.
- [ ] Support compute shaders.
- [ ] Add GLSL target profiles.
- [ ] Validate generated shaders.

## Phase 6 — SPIR-V Backend

- [ ] Implement SPIR-V module generation.
- [ ] Implement instruction encoding.
- [ ] Add type and constant declarations.
- [ ] Implement function and control-flow generation.
- [ ] Support shader entry points.
- [ ] Implement resource and binding decorations.
- [ ] Validate generated SPIR-V modules.

## Phase 7 — Optimization

- [ ] Constant folding.
- [ ] Dead code elimination.
- [ ] Constant propagation.
- [ ] Expression simplification.
- [ ] Function inlining.
- [ ] Configurable optimization levels.

## Phase 8 — Reflection and Resource Management

- [ ] Implement shader reflection.
- [ ] Extract resource bindings.
- [ ] Extract uniform and storage buffer layouts.
- [ ] Extract vertex input and output information.
- [ ] Expose reflection through the public API.

## Phase 9 — Tooling and Integration

- [ ] Implement command-line interface.
- [ ] Add shader compilation and output options.
- [ ] Implement shader caching.
- [ ] Add dependency tracking.
- [ ] Support incremental compilation.
- [ ] Add shader hot reload.
- [ ] Integrate with game engines.

## Phase 10 — Conformance and Release

- [ ] Expand WGSL language support.
- [ ] Add WGSL conformance tests.
- [ ] Add backend regression tests.
- [ ] Test across graphics drivers and platforms.
- [ ] Improve compilation performance.
- [ ] Document compiler API and supported features.
- [ ] Prepare initial stable release.

---

**Current Status:** Early Development

**Targets:** WGSL → SPIR-V / GLSL

**Implementation Language:** Zig
