# 트러블슈팅: 100MHz 타이밍 미달 (WNS -0.114ns)

| 항목 | 내용 |
|---|---|
| 날짜 | 2026-12-28 |
| 대상 | 멀티사이클 RV32I CPU + APB 주변장치 (`rv32i_top`) |
| 환경 | Basys 3 (xc7a35tcpg236-1), Vivado 2020.2, 100MHz |
| 관련 파일 | `rtl/rv32i_datapath.sv` (`program_counter` 모듈과 `U_PC` 연결) |
| 상태 | 해결 완료 (WNS +0.136ns, 보드 동작 확인) |

## 1. 문제

시뮬레이션과 합성은 정상이었지만 Implementation에서 100MHz 타이밍을 만족하지 못했다.

```text
CRITICAL WARNING: [Timing 38-282] The design failed to meet the timing requirements.
```

| 지표 | 결과 |
|---|---|
| WNS (가장 부족한 경로의 여유) | -0.114ns |
| TNS (부족한 시간의 합) | -0.230ns |
| 실패한 endpoint | 6338개 중 5개 |
| WHS (Hold 여유) | +0.024ns (정상) |

동작 시뮬레이션은 게이트와 배선의 지연을 계산하지 않으므로 이 문제가 드러나지 않는다. 이 상태로 보드에 올리면 온도나 전압에 따라 PC 값이 잘못 저장될 수 있다.

## 2. 원인

가장 느린 경로는 명령어 레지스터에서 다음 PC 레지스터까지였다.

```text
시작: U_RV32I_DATAPATH/instr_reg_reg[14]
끝  : U_RV32I_DATAPATH/U_PC/exe_pc_next_reg[29]
지연: 10.095ns (로직 3.955ns + 배선 6.140ns), 로직 20단 (CARRY4 12개)
```

RTL에는 덧셈기 두 개와 선택기가 따로 적혀 있다.

```systemverilog
assign pc_plus_4   = current_pc + 32'd4;
assign pc_plus_imm = current_pc + imm_ext;
assign pc_next     = jalr ? {alu_result[31:1], 1'b0} :
                     (jal || (branch && b_taken)) ? pc_plus_imm : pc_plus_4;
```

경로에 CARRY4가 12개나 이어져 있어, 합성기가 덧셈기를 합치면서 **분기 비교가 끝난 뒤에 32비트 덧셈을 시작하는 구조**가 된 것으로 판단했다. 덧셈을 다른 단계로 옮기자 이 경로가 최악 경로에서 사라졌다.

```text
EXECUTE 한 클럭: 분기 비교 → 더할 값 선택(4 또는 imm) → 32비트 덧셈 → 저장
```

## 3. 해결 방법

PC 덧셈을 EXECUTE에서 DECODE로 옮겼다. DECODE에서 `PC+4`와 `PC+imm`을 미리 계산해 레지스터에 저장하고, EXECUTE에서는 분기 결과에 따라 고르기만 한다.

```text
DECODE : PC+4, PC+imm 계산 → 레지스터에 저장
EXECUTE: 분기 비교 → 저장된 두 값 중 선택 → exe_pc_next에 저장
```

**① `U_PC` 연결**: 즉시값을 DECODE에서 바로 쓰도록 레지스터를 거친 `dec_imm` 대신 `imm_ext`를 연결한다.

```systemverilog
.imm_ext  (imm_ext),      // 기존: dec_imm
.decode_en(decode_en),    // 추가
```

**② `program_counter` 포트**: `decode_en` 입력을 추가한다.

```systemverilog
input logic decode_en,
```

**③ 덧셈**: 조합 회로를 레지스터로 바꾼다.

```systemverilog
// 수정 전
assign pc_plus_4   = current_pc + 32'd4;
assign pc_plus_imm = current_pc + imm_ext;

// 수정 후
always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
        pc_plus_4   <= 32'd0;
        pc_plus_imm <= 32'd0;
    end else if (decode_en) begin
        pc_plus_4   <= current_pc + 32'd4;
        pc_plus_imm <= current_pc + imm_ext;
    end
end
```

`current_pc`는 FETCH가 끝날 때 갱신되므로 DECODE에서는 이미 현재 명령어의 주소이다. 저장된 값은 EXECUTE에서 그대로 유지되므로 분기뿐 아니라 JAL, JALR의 복귀 주소와 AUIPC 결과에도 쓸 수 있다. 명령어당 클럭 수는 바뀌지 않는다.

## 4. 검토한 방법 비교

프로젝트 사본에서 배치배선까지 실행한 결과이다.

| 방법 | WNS | 특징 |
|---|---|---|
| 수정 전 | -0.114ns | 미달 |
| **PC 덧셈을 DECODE로 이동 (채택)** | **+0.136ns** | 긴 경로를 구조적으로 분리, 레지스터 64비트 추가, 클럭 수 동일 |
| `keep` 속성으로 덧셈기 합치기 방지 | +0.392ns | 2줄 수정으로 여유가 가장 큼, 합성기 지시에 의존 |
| Implementation directive를 Explore로 변경 | +0.130ns | RTL 수정 없음, 도구 설정에 의존 |
| 배선 후 `phys_opt_design` 추가 | +0.032ns | RTL 수정 없음, 여유가 매우 작음 |

`keep` 방식의 여유가 더 컸지만, 합성기 지시에 기대지 않고 한 클럭에 몰린 연산을 단계별로 나누는 DECODE 방식을 선택했다. 타이밍 여유가 부족해지면 `keep` 방식을 다시 검토한다.

## 5. 검증

타이밍은 수정한 프로젝트를 Vivado에서 다시 합성, 배치배선한 결과이다.

| 항목 | 결과 |
|---|---|
| 배치배선 후 타이밍 | 모든 제약 만족 (WNS +0.136ns, WHS +0.030ns, 실패 endpoint 0개) |
| ISA 자가검증 (시뮬레이션) | 명령어 37개 통과, 수정 전과 같은 630클럭 |
| 오류 검출 능력 (시뮬레이션) | 명령어 37개의 결과를 하나씩 일부러 틀리게 했을 때 모두 실패로 판정 |
| C 프로그램 (시뮬레이션) | 자가진단 통과, UART `PASS` 출력, 스위치 → LED, UART 에코, `1234` 수신 → FND 1234 확인 |
| 래치 | 0개 (Report Utilization의 Register as Latch) |
| 비트스트림 | 생성 완료, DRC 위반 0개 |
| 보드 | Basys 3에서 동작 확인 |

수정 후 가장 느린 경로는 PC가 아니라 `instr_reg`에서 레지스터 파일 쓰기까지의 경로(9.399ns)로 바뀌었다.

진행 결과:

- [x] `rtl/rv32i_datapath.sv`에 수정 반영
- [x] 합성과 Implementation을 다시 실행해 WNS가 0 이상인지 확인 (+0.136ns)
- [x] 비트스트림 생성 후 보드 동작 확인

## 6. 배운 점

- 시뮬레이션 통과가 보드 동작을 보장하지 않는다. Implementation 후 WNS와 WHS를 반드시 확인해야 한다.
- RTL에 병렬로 적은 연산도 합성기가 직렬 구조로 바꿀 수 있으므로, 타이밍 리포트에서 실제 경로를 확인해야 한다.
- RTL이나 `.mem`을 바꾸면 배치배선 결과도 달라지므로 빌드할 때마다 WNS를 다시 확인한다.
