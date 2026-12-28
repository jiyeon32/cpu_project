# cpu_project

## 파일 구조

```text
cpu_project/
├── rtl/
│   ├── rv32i.sv               # Top 모듈(rv32i_top): CPU, ROM, APB 주변장치 연결
│   ├── rv32i_cpu.sv           # CPU 코어: Control Unit + Datapath 연결
│   ├── rv32i_control_unit.sv  # 멀티사이클 FSM 및 제어 신호 생성
│   ├── rv32i_datapath.sv      # 레지스터 파일, ALU, 즉시값 확장, PC
│   ├── rv32i_pkg.sv           # opcode, 명령어 타입, FSM 상태 정의
│   ├── instruction_mem.sv     # 명령어 ROM
│   ├── rv32i_instr.mem        # 명령어 ROM 초기화 파일(기계어)
│   ├── apb_requester.sv       # APB Requester: 버스 FSM, 주소 디코더, MUX
│   ├── apb_data_mem.sv        # APB 데이터 RAM
│   ├── apb_gpi.sv             # APB GPI(8비트 입력)
│   └── apb_gpo.sv             # APB GPO(8비트 출력)
├── sw/                        # C 언어 검증 코드(추가 예정)
├── tb/
│   └── tb_32i.sv              # Top 테스트벤치
├── Basys-3-Master.xdc         # Basys 3 보드 핀 제약 파일
└── README.md
```

## 역할 분담

| 담당자 | 담당 기능 | 추가 담당 업무 |
| :---: | --- | --- |
| 지연 | APB Completer (FND) | - 전체 Top 블록 다이어그램 작성<br>- 관련 내용 조사·정리 지원<br>- PC 4Byte 데이터 통신: UART to FND 출력 구현 |
| 제영 | APB Completer (UART) | - APB UART Completer RTL 설계 및 구현<br>- CPU 및 APB Requester 연동<br>- UVM 검증을 통한 Scoreboard 출력 및 Coverage 확보<br>- 촬영 및 편집<br>- 관련 내용 조사·정리 지원 |
| 동민 | APB Completer (GPI·GPO·GPIO) | - APB 기반 GPI·GPO·GPIO RTL 설계 및 구현<br>- DDR·ODR·IDR 레지스터 구성<br>- CPU 및 APB Requester 연동<br>- UVM 시나리오 및 스코어보드 검증<br>- Basys3 XDC 설정 및 비트스트림 생성<br>- 시뮬레이션 파형 분석 |
| 현서 | Multi-Cycle CPU + APB RAM<br>센서 제어(Sensor Control) | - 보드 시연<br>- 기능 통합(각 RTL 모듈을 하나의 Top으로 연결)<br>- C 언어 검증 코드 취합 및 통합 시뮬레이션<br>- ISA 검증<br>- 관련 내용 조사·정리 지원 |
| 공통 | 각자 담당 기능 | - 시나리오 작성 및 테스트벤치·시뮬레이션<br>- C 언어 검증 코드 작성<br>- 기능별 블록 다이어그램·FSM·ASM 작성(draw.io)<br>- 담당 파트 PPT 작성<br>- 트러블슈팅 논의 및 정리(문제·원인·해결 방법) |
