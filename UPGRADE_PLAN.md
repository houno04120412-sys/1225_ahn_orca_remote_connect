# 워크플로 업그레이드 계획서

노트북·데스크톱·모바일 연결 실패와 Orca 관련 문제에서 얻은 교훈을 이 저장소 워크플로에 반영하고,
다른 컴퓨터(Windows 데스크톱·Linux 노트북·Android 모바일)에도 바로 적용할 수 있게 만드는 계획입니다.

## 1. 사용자 지시(확정)

- 다른 세션에서 겪은 노트북·데스크톱·모바일 연결 실패와 Orca 문제의 조치·노하우를 적용한다.
- 연결 구조를 **1군 Tailscale(직접 연결), 2군 릴레이(Orca Relay/페어링 경로)** 로 설정한다.
- 지금 쓰는 Tailscale 설정을 그대로 적용할 수 있게 절차와 검증으로 만든다.
- 다른 데스크톱·노트북·모바일에 바로 적용하면 순탄하게 적용되게 추가 작업한다.
  - 컴퓨터는 Windows + PowerShell 5.1, 모바일은 Android를 전제로 한다.
- 먼저 이 계획서를 만들고, 그다음 구현한다.

## 2. 조사 결과: 현재 상태

| 항목 | 현재 상태 |
|---|---|
| 저장소 구성 | `README.md`, `PLAN.md`, `CHECKLIST.md`, `scripts/{inspect.ps1, inspect-linux.sh, workflow.ps1}`, `tests/{inspect, inspect-linux, workflow}` |
| 기존 스크립트 | Windows/Linux 읽기 전용 사전 점검 + `-DryRun` 단계 안내만 있음. 네트워크·Tailscale 점검 기능 없음 |
| 기존 테스트 | PowerShell(`powershell.exe` 5.1) 실행 테스트와 Bash 테스트. 출력 문자열·읽기 전용 플래그를 검증 |
| 안전 원칙 | 첫 실행 읽기 전용, 사용자 파일·앱 미변경, 시스템 변경은 개별 승인, 라우터 포트 공개 금지, 비밀값 저장소 금지 |

이번 조사에서 읽기 전용으로 현장 상태를 확인했습니다 (개인 주소·호스트명은 저장소에 넣지 않고 일반화합니다).

- Windows `tailscale status`: 데스크톱(Windows), 노트북(Linux, `active; direct`), Android 모바일이
  Tailnet에 있고, 일부 기기는 Tailscale 릴레이(DERP)로 표시됩니다. 모바일↔데스크톱 Tailscale 직접 응답 사례(8ms)도 확인됐습니다.
- `tailscale dns status`: Tailscale DNS 사용 켜짐, MagicDNS 켜짐(테일넷 접미사), 전역 리졸버에
  `8.8.8.8, 8.8.4.4, 1.1.1.1, 1.0.0.1` 포함(IPv6 자동 추가), Split DNS는 테일넷 도메인만, 시스템 DNS(ISP)는 Override로 사용하지 않음.
- Windows 네트워크: Tailscale 어댑터 DNS가 `100.100.100.100`, NRPT 규칙 `.` → `100.100.100.100`,
  Tailscale 인터페이스 메트릭(예: 5)이 이더넷(예: 25)보다 낮아 우선순위가 올바릅니다.
- WSL: `/etc/resolv.conf` nameserver는 WSL 프록시(`10.255.255.254`), search 도메인은 테일넷 접미사,
  `100.x` 경로가 eth0(Windows 미러링 네트워크)에 있습니다. 즉 WSL은 Windows 호스트의 Tailnet 경로를 상속합니다.
- `tailscale serve status`: 데스크톱 WSL Orca 런타임 포트(6800/6801)가 `127.0.0.1:<현재 orcad 포트>`로
  전달됩니다. orcad는 `127.0.0.1`에만 바인드하므로 이 serve 경로가 노트북의 1군 경로입니다.
- Orca: Windows 데스크톱 Orca가 작업·계정 호스트(예: 6768)이고 WSL Orca 런타임이 실행 백엔드입니다.
  Orca 포트는 호스트·버전·재시작에 따라 달라집니다(WSL 6801→6802 이동 사례, Windows 6768).
  그래서 포트는 고정하지 않고 **파라미터로 받습니다**.
- `orca pair` 도움말로 확인한 사실: 모바일은 같은 네트워크/tailnet이면 `--address <호스트>`로 직접 페어링하고,
  `--relay`를 주면 Orca 계정 로그인이 된 호스트의 Relay(나가는 443)를 예비 경로로 씁니다.
  페어링 코드는 호스트의 readiness/관리용 코드를 다른 기기가 재사용하지 않습니다.

조사 근거: 지시문의 세션 ID는 다른 채팅 참조였고 파일명으로는 찾지 못했지만, 같은 폴더의 관련 세션
트랜스크립트에서 제목·내용을 확인했고, 봇 `MEMORY.md`, 관련 프로젝트(`1210_orca_settigns` 등)의 실제 스크립트와
문서(연결 등급, WSL 끊김, 부팅 복구, 모바일 사용량 브리지, 페어링 가드), 현장 읽기 전용 확인으로 확정했습니다.

## 3. 다른 세션에서 뽑은 교훈 (일반화된 것만 기록)

| 증상 | 원인/배경 | 조치 원칙 | 이 저장소 반영 |
|---|---|---|---|
| 재부팅 뒤 노트북이 데스크톱에 영구히 안 붙음 | Windows 종료 뒤 orcad가 포트를 옮겼는데(6801→6802) Tailscale serve 목표와 노트북 주소가 옛 포트에 고정 | 공개 포트는 고정하고 serve 목표를 현재 orcad 포트로 자동 추적·점검. 포트는 파라미터로 확인 | `check-network`의 serve/Orca 포트 확인, 문제 해결 표, 새 기기 절차 |
| 부팅 뒤 WSL/Orca가 안 뜸 | 부팅 직후 Orca가 WSL 호스트를 한 번도 안 띄우고 재시도하지 않음, WSL interop 사망 | WSL keeper·Orca WSL 부팅 와치독으로 감시·1회 복구, 부팅 뒤 검증 스크립트 실행 | 문제 해결 표 + 점검 항목(현장 확인 표시) |
| 노트북 연결이 `03:02` Windows 종료 뒤 끊김 | 예기치 않은 종료로 WSL·Tailscale·Orca가 함께 죽음 | 종료·재부팅 뒤 재연결을 전제로 진단, 상시 감시 확인 | 문제 해결 표 + 점검 스크립트 상태 확인 |
| 재부팅 후 창이 최상위(topmost)로 떠서 작업 방해 | 부팅 자동 실행 창 배치 설정에 `topmost: true` | 부팅 배치 설정에서 topmost를 넣지 않음. 이미 있으면 사용자 승인 후 해제 | 문제 해결 표(읽기 전용 확인만 자동화) |
| WSL Orca 연결 끊김·Claude 로그인 문제 | WSL 호스트와 Windows 데스크톱 호스트 혼동, 재시작 뒤 런타임 미기동, 관리용 페어링 코드를 다른 기기가 재사용해 `unauthorized` | Windows 데스크톱 Orca를 작업·계정 호스트, WSL은 실행 백엔드로 분리. 기기별 전용 페어링(`orca pair --address <tailnet>`), 관리 코드 재사용 금지 | 1군/2군 구조 문서, 문제 해결 표, 새 기기 페어링 절차 |
| 휴대폰이 WSL 호스트에 직접 붙으면 계정·사용량이 `계정 로드 중…`에서 멈춤 | WSL 관리형 orcad는 계정 서비스가 없어 `accounts.list`/`subscribe`를 `accounts_managed_by_desktop`으로 거부 | 모바일은 **Windows 데스크톱 Orca 호스트**에 페어링. 이미 WSL에 붙었다면 데스크톱 호스트로 다시 페어링(브리지는 현장 선택) | 1군/2군 구조·문제 해결 표에 명시, 점검 항목 |
| 모바일 중복 보고 | 노트북이 데스크톱 WSL에 직접 연결돼 알림이 한 번 더 전달되고, 같은 휴대폰이 데스크톱에도 직접 페어링 | 호스트마다 최신 휴대폰 페어링 1개만 유지. `via <기기>` 위임 행은 함부로 revoke하지 않음 | 문제 해결 표 + 신규 기기 페어링 정리 절차 |
| 휴대폰 알림이 업무 중에도 옴 | 항상 알림 설정 | 사용자 확정 설정 유지: `onlyWhenDesktopAway: true`(데스크톱·노트북을 3분 이상 안 쓰거나 잠금일 때만). 변경은 승인 게이트 | 문제 해결 표(설정 변경 없음) |
| 노트북 잠금화면·절전에서 연결 끊김, 화면이 어두움 | 덮개 닫기·유휴 절전·디밍 정책 | AC 전원일 때 덮개 닫기 무시 등 전원 정책은 승인 후 확인. 자동 변경 없음 | 문제 해결 표 |
| 모바일 Relay가 꺼짐(`Signed out`) | Linux Orca 실행기의 `--password-store`가 실행마다 달라 키링에 저장된 계정 세션을 못 풂 | 노트북 Orca 실행기를 `--password-store=kwallet6` 등으로 고정하고 `orca auth status` 확인 | 문제 해결 표 |
| WSL DNS가 Windows와 다름 | WSL은 자체 `resolv.conf`(프록시 DNS)를 쓰고 Windows Tailnet 경로를 상속 | WSL에서 `tailscale` 명령이 없어도 `ip route`의 `100.x` 경로와 search 도메인으로 판단 | Linux 점검 스크립트에 WSL 케이스 반영 |
| Orca 포트가 환경마다 다름(6800/6801/6802/6768 등) | 호스트·버전·재시작 때 포트 이동 | 포트 고정 금지, 점검 시 파라미터로 확인 | 점검 스크립트 `-OrcaPort`/`-ProbeHost` 파라미터 |
| Tailscale 경로가 direct가 아니라 relay(DERP)로 표시 | NAT/방화벽 때문에 직접 연결 실패 | 1군은 direct 우선, relay(DERP)도 Tailscale 경로로 허용, 그래도 불안정하면 2군 Orca Relay 사용. 방화벽·라우터 공개 금지 | `check-network` 상태 분류, 문제 해결 표 |

## 4. 목표 구조: 1군 Tailscale + 2군 릴레이

```text
1군 (주 경로): Tailnet 직접 연결 (MagicDNS 또는 100.x 주소)
  Linux 노트북 Orca ── tailnet ──┐
  Android Orca 앱 ──── tailnet ──┤→ Windows 데스크톱 Orca (작업·계정 호스트)
                                  │    └─ WSL Orca 런타임 (코드·빌드·AI 실행 백엔드)
                                  │       (Windows tailscale serve: 6800/6801 → 127.0.0.1:<현재 포트>)
2군 (예비 경로): Orca Relay / 페어링 경로
  모바일·노트북 ── Orca Relay(나가는 443, 호스트 Orca 계정 로그인 필요) ──┘
```

- 1순위는 Tailnet 직접 연결입니다. `tailscale status`에서 `active; direct`가 이상적이고,
  `active; relay "..."`(DERP)도 Tailscale 경로로 동작하지만 직접 연결보다 느릴 수 있습니다.
- Windows 데스크톱의 WSL 런타임은 `127.0.0.1`에만 바인드하므로, 노트북은 Windows 쪽
  `tailscale serve`(예: `tcp://<tailnet-host>:6801 → 127.0.0.1:<현재 orcad 포트>`)를 통해 들어갑니다.
  orcad 포트가 바뀌면 serve 목표도 따라가야 합니다.
- 2군은 Orca Relay/페어링 경로입니다. 모바일은 `orca pair --mobile --relay`(호스트가 Orca 계정에
  로그인돼 있어야 함)로 Relay 예비 경로를 두고, tailnet이 되면 `--address <tailnet-host>` 직접 경로를 씁니다.
- 모바일은 **Windows 데스크톱 Orca 호스트**에 페어링합니다(WSL 호스트에 직접 붙이면 계정·사용량 표시 문제).
  노트북은 `orca pair --address <tailnet-host>`로 자기 전용 오프를 받습니다(관리용 페어링 코드 재사용 금지).
- 호스트마다 휴대폰 페어링은 최신 1개만 남깁니다.
- 이 워크플로 스크립트는 어느 경로가 살아 있는지 **읽기 전용으로 점검만** 하고, 경로·설정을 바꾸지 않습니다.

한 경로가 죽었을 때 점검 순서(읽기 전용):

1. `tailscale status` — 대상 기기가 `active`인지, `direct`인지 `relay`인지 확인합니다.
2. `tailscale ping <기기>` 또는 TCP 도달 확인 — Tailnet 주소로 닿는지 확인합니다.
3. `tailscale serve status`와 현재 Orca 포트 — serve 목표가 현재 포트를 가리키는지 확인합니다.
4. Orca 포트 도달 확인(파라미터로 받은 호스트·포트) — 호스트 Orca가 떠 있는지 확인합니다.
5. 그래도 실패하면 2군(Orca Relay/페어링)으로 접속을 시도하고, 모바일은 데스크톱 호스트 페어링을 확인합니다.
6. 두 경로 모두 실패하면 방화벽·라우터 공개로 우회하지 않고 원인을 기록해 중단합니다(기존 안전 원칙 유지).

## 5. Tailscale DNS 목표 상태와 검증

관리 콘솔(관리자 권한 작업이므로 사람이 직접 합니다. 스크립트는 변경하지 않습니다).

1. DNS → Global nameservers에 `8.8.8.8`, `8.8.4.4`, `1.1.1.1`, `1.0.0.1`을 넣습니다(IPv6는 콘솔이 자동 추가).
2. **Override DNS servers**를 켭니다. 그래야 ISP 시스템 DNS를 쓰지 않고 위 리졸버를 씁니다.
3. **MagicDNS**를 켭니다(테일넷 접미사 도메인 발급). Split DNS는 테일넷 도메인(`ts.net`)만 받습니다.
4. 각 기기에서 Tailscale 앱의 DNS 사용(`accept-dns`)을 켭니다.

Windows(PowerShell 5.1)에서 읽기 전용으로 검증하는 기대값:

| 확인 항목 | 기대값 | 명령 |
|---|---|---|
| Tailscale 실행·피어 상태 | 실행 중, 대상 기기 `active`(direct 우선) | `tailscale status` |
| Tailscale DNS | enabled, MagicDNS enabled | `tailscale dns status` |
| 리졸버 목록 | `8.8.8.8`, `8.8.4.4`, `1.1.1.1`, `1.0.0.1` 포함 | `tailscale dns status` |
| 어댑터 DNS | Tailscale 어댑터가 `100.100.100.100` | `Get-DnsClientServerAddress` |
| NRPT | `.`(전체) → `100.100.100.100` 규칙 존재 | `Get-DnsClientNrptRule` |
| 인터페이스 메트릭 | Tailscale(예: 5) < 이더넷(예: 25) | `Get-NetIPInterface` |
| 이름 해석 | `100.100.100.100`, `8.8.8.8`, `1.1.1.1` 모두로 `google.com` 해석 성공 | `Resolve-DnsName` |
| WSL DNS | nameserver 존재(프록시 `10.255.255.254` 가능), search에 테일넷 접미사 | `wsl.exe -e cat /etc/resolv.conf` |

Linux 노트북/WSL에서 검증하는 기대값:

| 확인 항목 | 기대값 | 확인 |
|---|---|---|
| Tailscale 상태 | 기기 표시·`tailscale dns status`에서 DNS enabled | `tailscale status`, `tailscale dns status` |
| DNS 설정 | nameserver 존재, search에 테일넷 접미사 | `/etc/resolv.conf` |
| Tailnet 경로 | `100.x` 경로 존재 (WSL은 Windows 상속 경로) | `ip route` |

기대값과 다르면 점검 스크립트가 `WARN/FAIL`과 함께 다음 행동을 알려줍니다.
설정 변경(콘솔 토글, `tailscale set`, DNS 변경)은 **승인 게이트 뒤에만** 사람이 합니다.
원복은 콘솔에서 Override/MagicDNS를 끄거나, 기기에서 Tailscale DNS 사용을 끄는 것입니다.

## 6. 파일별 변경 계획

| 파일 | 변경 |
|---|---|
| `UPGRADE_PLAN.md` (신규) | 이 계획서 |
| `scripts/check-network.ps1` (신규) | Windows PS 5.1 읽기 전용 네트워크 점검. Tailscale 상태·DNS·serve·NRPT·어댑터 DNS·메트릭·`Resolve-DnsName`·WSL `resolv.conf`·Orca 포트 도달. `-AsJson`, `-SkipResolve`, `-SkipWsl`, `-ProbeHost`, `-OrcaPort`, `-TailscaleExe` |
| `scripts/check-network-linux.sh` (신규) | Linux/WSL용 같은 점검(Bash). tailscale 유무, `resolv.conf`, `100.x` 경로, WSL 감지, 선택적 ping·포트 도달 |
| `scripts/workflow.ps1` | 드라이런에 Tailscale 설치·DNS 적용·네트워크 검증 단계와 새 막힘·예외 경로 추가 (기존 단계 문구는 유지) |
| `scripts/inspect.ps1` | `TailscalePresent` 읽기 전용 필드 추가 |
| `scripts/inspect-linux.sh` | Tailscale 유무·WSL 여부·첫 nameserver 읽기 전용 출력 추가 |
| `docs/TAILSCALE_DNS.md` (신규) | 콘솔 설정 절차, 기대값 표, 변경 전 기록·원복 방법, 승인 게이트 |
| `docs/NEW_DEVICE.md` (신규) | 다른 데스크톱·노트북·모바일 적용 가이드와 자리표시자 설정 예시 |
| `docs/TROUBLESHOOTING.md` (신규) | 증상별 문제 해결 표(3절 교훈을 실행 순서로 정리) |
| `docs/device.example.json` (신규) | 기기 값 예시 파일. 실제 값은 `device.local.json`으로 복사해 로컬에만 보관, 커밋 금지 |
| `.gitignore` (신규) | `device.local.json` 등 로컬 전용 파일 제외 |
| `tests/check-network.tests.ps1` (신규) | PS 5.1 파싱 검사 + `-SkipResolve` 실행 구조 검사 + 금지 명령 정적 검사 |
| `tests/check-network-linux.tests.sh` (신규) | `bash -n` 파싱 + 실행 출력 검사 + 금지 명령 정적 검사 |
| `tests/workflow.tests.ps1` | 새 단계 문구 기대값 추가 |
| `tests/inspect.tests.ps1`, `tests/inspect-linux.tests.sh` | 새 읽기 전용 필드 기대값 추가 |
| `README.md`, `PLAN.md`, `CHECKLIST.md` | 새 구조·스크립트·문서와 일치하게 갱신 |

## 7. 검증 방법

1. 기존 테스트 3종(`inspect`, `workflow`, `inspect-linux`)이 깨지지 않는지 확인합니다.
2. 새 테스트 2종(`check-network` PS/Bash)을 추가해 실제로 실행합니다.
3. 모든 `.ps1`을 Windows PowerShell 5.1(`powershell.exe`)로 파싱하고 실행해 문법 오류가 없는지 확인합니다.
   (WSL에는 `pwsh`가 없습니다.)
4. 점검 스크립트는 읽기 전용입니다. 정적 검사로 설정 변경 명령(`tailscale set/up/down`, DNS 설정 cmdlet,
   방화벽 cmdlet 등)이 스크립트에 없는지도 확인합니다.
5. 실제 Tailscale 상태는 현장 기기에서 `check-network`를 실행해 확인합니다. 이 저장소 테스트는
   환경 의존 값(실제 IP·기기명)을 단언하지 않고 구조와 읽기 전용 경계만 단언합니다.

## 8. 위험·원복

- 네트워크 점검 스크립트는 시스템 정보를 읽고 화면에 출력만 합니다. 파일도 만들지 않습니다.
- Tailscale DNS 콘솔 변경은 되돌릴 수 있습니다(Override 끄기, MagicDNS 끄기, 기기 DNS 끄기).
  변경 전 현재 값을 기록해 두는 절차를 문서에 적습니다.
- `tailscale serve` 목표 변경·Orca 페어링 변경은 이 저장소가 자동으로 하지 않습니다. 필요하면 사람이 승인 후
  하고, 원래 값(serve 목표, 페어링 기기 목록)을 먼저 기록합니다.
- 이 저장소 변경의 원복은 `git revert`입니다. 사용자 기기의 파일·앱은 건드리지 않습니다.
- 비밀값(토큰·키·계정·개인 IP·호스트명)은 문서와 예시에 넣지 않습니다. 예시는 자리표시자만 씁니다.

## 9. 다른 기기에 적용하는 절차 (요약)

자세한 절차는 `docs/NEW_DEVICE.md`에 있습니다.

1. 사전 점검: 각 기기에서 `inspect`/`inspect-linux` 읽기 전용 점검.
2. Tailscale 설치·로그인(기기별, 사람이 직접). DNS는 `docs/TAILSCALE_DNS.md` 절차대로 콘솔에서 적용.
3. 네트워크 검증: Windows에서 `check-network.ps1`, Linux에서 `check-network-linux.sh` 실행.
4. Orca 설치: 데스크톱(호스트) → 노트북(tailnet 주소로 연결) → 모바일(데스크톱 호스트에 페어링, Relay 예비).
5. 검증: 전용 테스트 작업으로 세션·재접속·작업 위치(데스크톱)를 확인.
6. 실패하면 `docs/TROUBLESHOOTING.md` 표를 따르고, 막힌 단계는 기록만 남깁니다.

## 10. 하지 않을 것 (기존 안전 원칙 유지)

- 라우터 포트 공개, 방화벽 규칙 변경, 공격적 우회 — 하지 않습니다.
- 자동 설치·자동 설정 변경 — 하지 않습니다. 설치와 설정은 사람이 승인 후 직접 합니다.
- 사용자 파일·앱 열람·수정·삭제 — 하지 않습니다.
- 확인되지 않은 Orca UI·명령 단정 — 하지 않고 "현장 확인"으로 표시합니다.

## 11. 남은 현장 확인 항목

- [ ] Windows 데스크톱 ↔ Linux 노트북 Orca 실제 연결 경로(Remote Orca Server/SSH target) 버전별 확인
- [ ] Android를 데스크톱 호스트에 페어링하는 실제 UI 절차와 Relay 예비 경로 확인
- [ ] 기기별 Orca 포트(호스트마다 다름) 확정 — 점검 시 파라미터로 확인
- [ ] 실제 저사양 노트북에서 `check-network-linux.sh` 실행 확인
- [ ] 재부팅 뒤 재연결 자동 여부 확인(WSL keeper·Orca WSL 부팅 와치독·Tailscale serve 목표 추적)
- [ ] 새 기기에서 Tailscale DNS(Override·MagicDNS) 콘솔 설정 재현 확인
