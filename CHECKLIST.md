# 실행 및 인수 체크리스트

## 구현 게이트

- [x] `PLAN.md`에 목표, 수용 기준, 처리 모듈, 안전 경계와 미확정 조건을 기록했어요.
- [x] Windows 데스크톱과 Linux 노트북용 읽기 전용 점검 스크립트를 만들었어요.
- [x] 처음 실행은 결과 파일이나 시스템 변경을 만들지 않아요.
- [x] 연결 지원이 확인되지 않은 Orca/SSH 기능을 자동 실행하지 않아요.
- [x] 개발 환경의 Windows PowerShell 5.1에서 화면/JSON 출력 및 읽기 전용 경계 테스트 통과
- [x] Linux Bash 점검 테스트 통과(현재 WSL2만, 실제 노트북은 미실행)
- [x] 데스크톱→노트북→모바일 10단계 드라이런 및 예외 경로 검사 통과
- [x] 드라이런은 설치·최적화·정리·네트워크·설정 작업을 수행하지 않아요.
- [x] 접근 가능한 Windows 11의 읽기 전용 점검 통과(설치/설정/정리 없음)
- [x] WSL Linux의 읽기 전용 점검 통과(실제 저사양 노트북 검증으로 간주하지 않음)
- [x] Orca 상태/환경 조회: 현재 로컬 Linux 런타임만 보이고 저장된 원격 환경은 없음
- [ ] PowerShell 7 및 실제 오래된 노트북에서 현장 실행 확인
- [x] 공식 Orca 문서에서 Windows/Linux desktop과 Android 동반 앱의 배포 지원 확인
- [x] `UPGRADE_PLAN.md`에 1군 Tailscale·2군 Relay 구조, 교훈, 파일별 변경, 검증·원복, 새 기기 절차 기록
- [x] Windows 읽기 전용 네트워크·Tailscale 점검 `scripts/check-network.ps1` 추가(PowerShell 5.1 파싱·실행 검사 통과)
- [x] Linux/WSL 읽기 전용 네트워크·Tailscale 점검 `scripts/check-network-linux.sh` 추가(문법·실행 검사 통과)
- [x] `scripts/workflow.ps1 -DryRun`에 Tailscale DNS·네트워크 검증·serve·Relay 예외 경로 추가(테스트 통과)
- [x] `docs/TAILSCALE_DNS.md`, `docs/NEW_DEVICE.md`, `docs/TROUBLESHOOTING.md`, `docs/device.example.json` 추가
- [x] `docs/MOBILE_ANDROID.md` 추가 — Android USB 테더링 연결 → ADB 제어 연결(Tailscale→LAN→USB, `adb tcpip 5555`) → 사용자 데이터를 지우지 않는 모바일 최적화 절차
- [x] `scripts/workflow.ps1 -DryRun`에 Android USB 테더링·ADB 제어 연결·데이터 비삭제 최적화 단계와 예외 경로 추가(테스트 통과)
- [x] `docs/device.example.json`에 모바일 테더링·제어 순서·`deleteUserData: false` 예시 추가
- [x] `tests/workflow.tests.ps1`에 모바일 13~15단계 순서·개수, 파괴적 명령 금지(정적 검사), 모바일 문서·예시 설정의 비삭제 계약 검사 추가(통과)
- [x] `docs/CONNECTION_ALTERNATIVES.md` 추가 — 모바일 Orca·ADB·네트워크와 노트북 Orca의 1안·2안·3안 대안, 사용자 설정 방식의 유지 항목, 장애 때 대책 순서
- [x] `README.md`·`PLAN.md`·`docs/MOBILE_ANDROID.md`·`docs/NEW_DEVICE.md`·`docs/TROUBLESHOOTING.md`·`docs/device.example.json`에 대안표·유지 설정(`keepAlive`) 반영
- [x] `scripts/workflow.ps1`에 연결 대안(1안·2안·3안)과 keep-alive 안내, 모든 대안 실패 예외 경로 추가(테스트 통과)
- [x] `.gitignore`에 `device.local.json` 등 로컬 전용 설정 제외
- [x] 새 테스트 2종(`tests/check-network.tests.ps1`, `tests/check-network-linux.tests.sh`) 통과, 기존 테스트 3종도 통과
- [ ] Windows desktop ↔ Linux 노트북의 Remote Orca Server/SSH target 실제 연결 경로 확인
- [ ] Android 모바일을 같은 데스크톱 작업 호스트에 페어링 확인(tailnet 직접 + Relay 예비)
- [ ] 전용 테스트 폴더로 데스크톱 작업 위치 및 재접속 확인
- [ ] 노트북 재접속 확인 후 공식 Android 설치 페이지와 카카오톡 복사용 한 문장 제공
- [ ] Android USB 테더링 연결과 Wi-Fi를 끈 상태(모바일 데이터)의 테일넷 TCP 확인
- [ ] 모바일 제어 연결(ADB `5555`)을 Tailscale → LAN → USB 순서로 확인하고 재부팅 뒤 복귀 확인
- [ ] 모바일 최적화는 승인된 비파괴 항목만 적용하고 문서·사진 등 사용자 데이터 삭제 0건·목록 해시 동일 확인
- [ ] 현장 사용자가 안전 경계·복구 안내 확인
- [ ] 다른 Windows 데스크톱·Linux 노트북·Android 모바일에서 `docs/NEW_DEVICE.md` 절차 재현 확인

## 이번 무변경 실험 결과

- Windows PowerShell 5.1에서 시스템 정보만 읽었어요. Windows 11 Home, 시스템 드라이브 여유 공간 약 554 GiB가 출력됐고 결과 파일은 만들지 않았어요.
- Linux 스크립트는 현재 WSL2 Ubuntu에서만 시험했어요. Linux 노트북 자체에 접속하지 않았어요.
- Orca CLI에서 로컬 Linux 런타임은 확인했지만 저장된 원격 환경은 비어 있었어요. 모바일 페어링도 이 세션에서 접근할 수 없어 확인하지 않았어요.
- 따라서 실제 Windows Orca↔Linux Orca 연결, Android 페어링, 성능 전후 비교는 현장 단계에서 남아 있어요.
- 검사 중 앱 설치, 사용자 파일 접근, 파일 삭제, 시스템/앱 설정 변경, 추가 프로그램 설치는 하지 않았어요.

## 드라이런·시뮬레이션 검증 (2026-12-31)

Windows PowerShell 5.1에서 `scripts/workflow.ps1 -DryRun`을 실행한 결과와 정적 검사 결과입니다. 실제 기기·휴대폰 설정은 바꾸지 않았습니다.

- 드라이런은 15단계를 순서대로 출력하고, 13~15단계(Android USB 테더링 → ADB 제어 연결 → 비삭제 최적화)가 들어 있어요.
- 예외 경로 4가지를 출력해요: USB 테더링 실패(충전 전용 케이블 등), ADB `unauthorized`/`offline`, USB·신뢰 Wi-Fi 없이 재부팅, 최적화 중 데이터 삭제 요구.
- `workflow.ps1`에는 삭제·변경 명령(`Remove-Item`, `pm clear`, `adb shell rm`, `adb uninstall` 등)이 없어요.
- `docs/MOBILE_ANDROID.md`와 `docs/device.example.json`은 테더링 `usb`, 제어 순서 `tailscale,lan,usb`, `deleteUserData: false`를 지켜요.
- 드라이런은 연결 대안(1안/2안/3안)과 `Keep-alive (user setting style)`(배터리 세이버 끔, Tailscale Always-on VPN lockdown 끔, Doze/Data Saver 예외, Boot Keeper, 비공개 DNS 유지)을 출력하고, 모든 대안 실패 예외 경로를 포함해요.
- `tests/workflow.tests.ps1`(15단계·순서·정적 검사·비삭제 계약·대안·keepAlive), `tests/inspect.tests.ps1`, `tests/check-network.tests.ps1`, `tests/inspect-linux.tests.sh`, `tests/check-network-linux.tests.sh` 모두 PASS.

## 업그레이드 검증 기록 (2026-12-29)

실행 환경: WSL에서 `powershell.exe`(Windows PowerShell 5.1)와 Bash 사용. 모든 점검 스크립트는 읽기 전용이며
파일을 만들거나 시스템 설정을 바꾸지 않았어요.

| 검사 | 결과 |
|---|---|
| `tests/inspect.tests.ps1` | PASS — 필수 시스템 필드 + `TailscalePresent` 확인 |
| `tests/workflow.tests.ps1` | PASS — 데스크톱→노트북→모바일 15단계(USB 테더링·ADB 제어 연결·비삭제 최적화 포함), Tailscale DNS·serve·Relay·모바일 WSL 오연결·ADB 권한/재부팅 예외 확인 |
| `tests/check-network.tests.ps1` | PASS — PS 5.1 파싱, JSON/텍스트 구조, 읽기 전용 경계, 금지 명령 정적 검사 |
| `tests/inspect-linux.tests.sh` | PASS — Linux 사전 점검 + WSL·Tailscale·DNS·Tailnet 경로 필드 |
| `tests/check-network-linux.tests.sh` | PASS — Bash 문법, 출력 필드, 닫힌 포트 WARN, 금지 명령 정적 검사 |
| `scripts/check-network.ps1` 현장 읽기 전용 실행 | Tailscale running, DNS/MagicDNS enabled, 필수 리졸버 4개, serve `6800->6802`/`6801->6802`, 어댑터 DNS `100.100.100.100`, NRPT `.` 규칙, 메트릭 5<25, `100.100.100.100`/`8.8.8.8`/`1.1.1.1` 해석 성공, WSL `resolv.conf` nameserver+테일넷 접미사 확인 |
| `scripts/check-network-linux.sh` 현장 실행 | WSL 환경 감지, `resolv.conf` nameserver·테일넷 접미사, `100.x` 경로 4개 확인 |

현장에서 실제 값이 바뀌는 작업(serve 목표 재지정, 페어링, DNS 콘솔 변경)은 하지 않았어요.
`docs/TROUBLESHOOTING.md`의 현장 확인 항목은 각 기기에서 확인해야 해요.

## 드라이런에서 확인한 예상 문제와 후속 작업

| 예상 문제 | 안전한 다음 행동 |
|---|---|
| 노트북 인터넷이 안 됨 | 승인된 네트워크 연결을 사용자가 확인한 뒤 읽기 전용 점검부터 다시 실행 |
| 세 기기 중 Orca 지원/설치 경로가 확인되지 않음 | 해당 기기 설치를 멈추고 공식 지원 근거를 확인해 보고 |
| 최적화 변경 승인 거절 | 거절한 변경은 건너뛰고, 다음 단계 조건을 충족하는지 다시 판단 |
| 페어링/재접속 실패 | 민감정보를 가린 오류만 확인하고 호스트·네트워크·정책을 읽기 전용으로 점검 |
| Android 공식 링크/UI 미확인 | 추측 링크를 보내지 않고 모바일 단계 보류 |
| Android USB 테더링이 안 됨(충전 전용 케이블·테더링 꺼짐) | 사용자가 데이터 케이블로 바꾸고 USB 테더링을 켠 뒤 읽기 전용으로 인터넷 연결 확인 |
| Android ADB가 `unauthorized`·`offline`이거나 재부팅 뒤 `5555`가 안 붙음 | 휴대폰 USB 디버깅 허용 확인, USB로 `adb tcpip 5555` 한 번 실행 또는 신뢰 Wi-Fi에서 무선 디버깅을 켜고 TLS 포트 연결 뒤 `5555` 승격. USB·신뢰 Wi-Fi 없이 모바일 데이터만으로 재부팅하면 자동 복구 불가(제한 기록) |
| 모바일 최적화에서 데이터 삭제를 요구함 | 이 워크플로는 문서·사진·동영상·다운로드·앱 데이터를 절대 삭제하지 않음. 승인된 리소스 설정과 앱 캐시 정리(`pm trim-caches`)만 적용 |
| 원격 노트북/모바일이 현재 Orca에 등록되지 않음 | 로컬 점검만 완료로 기록하고 연결 테스트를 통과로 표시하지 않음 |
| 절전/방화벽/조직 정책이 연결 방해 | 정책 우회나 공용 포트 개방 없이 사용자 승인 범위의 대안을 검토 |

실제 최적화 스크립트와 Orca 설치·페어링 자동화는 장비 버전과 지원 경로를 확인한 뒤 별도 단계로 구현해야 해요. 현재 드라이런은 이 장비 조작을 시뮬레이션하지 않아요.

## 현장 확인 기록

| 확인 날짜 | 항목 | 결과/버전 | 확인자 |
|---|---|---|---|
|  | 데스크톱 Windows/Orca 지원 |  |  |
|  | Linux 노트북 배포판/Bash/Orca 버전 |  |  |
|  | 네트워크/인증 경로 |  |  |
|  | Android Orca 공식 배포 링크 |  |  |
|  | Windows desktop ↔ Linux 노트북 연결 방식 |  |  |
|  | 재접속/복구 |  |  |

## 중단 조건

- 사용자 파일·문서·앱을 읽거나 변경해야만 진행 가능한 경우
- 공식 Orca 호스트/클라이언트 지원 또는 앱 배포처를 확인하지 못한 경우
- 인터넷 전체에 원격 포트를 공개해야 하는 경우
- 승인되지 않은 관리자 권한/시스템 변경이 필요한 경우
- 노트북에서 빌드·대용량 작업을 해야만 성립하는 구성인 경우
