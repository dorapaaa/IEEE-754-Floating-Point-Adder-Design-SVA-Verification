# 32-Bit IEEE-754 Floating-Point Adder/Subtractor & SVA Verification

A modular, pipelined 32-bit single-precision **IEEE-754 Floating-Point Adder/Subtractor** implemented in **SystemVerilog** (Compliance 0) and verified against the **Berkeley HardFloat** golden reference model and **SystemVerilog Assertions (SVA)** in **Siemens Questa**.

---

## Architecture Overview

The top-level sequential wrapper (`fp_adder_top`) registers the inputs and outputs around the combinational datapath (`fp_adder`), achieving a **2-clock-cycle hardware latency**.

### Datapath & RTL Hierarchy (`rtl/`)
* **`round_pkg.sv`**: Defines the `round_t` enumerated type supporting all 5 IEEE-754 rounding modes (`IEEE_near`, `IEEE_zero`, `IEEE_ninf`, `IEEE_pinf`, `near_maxMag`).
* **`fp_adder.sv`**: Top-level combinational datapath integrating sign/magnitude comparison, exponent calculation, mantissa alignment/arithmetic, normalization, rounding, post-round normalization, and exception handling.
* **`exponent_calc.sv`**: Determines the larger exponent (`max_exp`), absolute exponent difference (`exp_diff`), and operand magnitude ordering (`sign_exp_diff`).
* **`mantissa_calc.sv`**: Aligns the smaller mantissa via a 49-bit shift path (`shifted_mant`), extracts **Guard (G)**, **Round (R)**, and OR-reduced **Sticky (S)** bits, and performs 27-bit mantissa addition or subtraction.
* **`norm_adder.sv` & `lzc.sv`**: Normalizes the 28-bit mantissa sum/difference using a 28-bit **Leading Zero Counter (`lzc`)** priority encoder for cancellation left-shifts or a 1-bit right-shift on carry-out, adjusting the exponent accordingly.
* **`round_adder.sv`**: Evaluates the GRS bits according to the active `round_t` mode and generates the 25-bit rounded mantissa along with the `inexact_bit` indicator.
* **`exception_adder.sv`**: Handles corner cases (`Zero`, `±Inf`, `NaN`, `Overflow`, `Underflow`) under Compliance 0 (denormals flushed to zero on input) and drives the 8-bit `status` bus (`inexact_f`, `huge_f`, `tiny_f`, `nan_f`, `inf_f`, `zero_f`).

---

## Verification & Results (`verif/`)

### 1. Self-Checking Testbench vs. Berkeley HardFloat
* Verified across **50,500 total test vectors** (500 exhaustive $10 \times 10$ corner-case combinations + 50,000 constrained-random vectors) spanning all **5 rounding modes**, achieving **100% pass rate (0 mismatches)**.
* **Reference Model Fix**: Identified and resolved a bug in the provided reference testbench where `NaN` detection checked only `exponent == 8'hFF` (misclassifying `±Inf` as `NaN`); added the non-zero mantissa condition (`&& |a[22:0]`) and aligned Quiet NaN payloads (`32'h7fc00000`).

| Test Category | Rounding Modes Tested | Total Vectors | Mismatches | Pass Rate |
| :--- | :---: | :---: | :---: | :---: |
| **Corner Cases** (`±0`, `±Inf`, `NaN`, `Denorm`, etc.) | All 5 modes | 500 | 0 | **100%** |
| **Random Vectors** (`$urandom`) | All 5 modes | 50,000 | 0 | **100%** |
| **Total** | **All 5 modes** | **50,500** | **0** | **100%** |

### 2. SystemVerilog Assertions (`sva_assertions.sv`)
Bound externally to the DUT without modifying synthesizable RTL:
* **Immediate Assertions (`test_status_bits`)**: Verifies mutual exclusivity across status flags (e.g., `Zero` vs. `Inf`/`NaN`/`Huge`, `Tiny` vs. `Huge`), guarded by `!$isunknown(status)` at $t = 0$.
* **Concurrent Assertions (`test_status_z_combinations`)**: Verifies `Zero` (`8'h00`), `Inf` (`8'hFF`), and `Huge` output exponent/mantissa encodings on `@(posedge clk)`, and checks 2-cycle pipeline input history (`$past(..., 2)`) to confirm `NaN` flags arise from `+Inf + (-Inf)`.

---

## Tools & Documentation
* **Language & Verification**: SystemVerilog (IEEE 1800), SystemVerilog Assertions (SVA)
* **Simulator & Reference**: Siemens Questa (Intel FPGA Edition), Berkeley HardFloat
* **Full Technical Report**: Available in Greek (including simulation waveforms and coverage logs) at [`docs/report_gr.pdf`](docs/report_gr.pdf).
