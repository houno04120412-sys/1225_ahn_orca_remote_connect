# 원격 작업 준비 워크플로우

Orca를 Windows 데스크톱·오래된 저사양 Linux 노트북·Android 모바일 모두에 설치하고 연결해요. 코드·빌드·AI 작업은 데스크톱에서 실행하고, 노트북과 모바일은 원격 제어와 상태 확인에 집중해요.

연결은 **1군 Tailscale(직접 연결) → 2군 Orca Relay/페어링(예비)** 순서로 씁니다. 자세한 구조와 업그레이드 계획은 [UPGRADE_PLAN.md](UPGRADE_PLAN.md)에 있어요.

## 기본 원칙

- 노트북의 사용자 파일·문서·사진과 설치된 앱은 읽거나 고치거나 삭제하지 않아요.
- 모바일에서도 문서·사진·동영상 등 사용자 데이터는 오래된 것이어도 절대 삭제하지 않아요.
- 처음 실행하는 점검은 시스템 정보만 읽고 결과 파일을 만들지 않아요.
- Orca/Tailscale/Windows/Android 지원 방식은 공식 안내와 실제 버전으로 확인하기 전까지 연결을 자동화하지 않아요.
- 시스템 설정, 설치, 방화벽, 전원 설정은 필요 항목과 원복 방법을 먼저 안내하고 사용자가 따로 승인한 뒤에만 진행해요.
- 외부에서 접속할 수 있도록 라우터 포트를 공개하지 않아요.

## 빠른 시작

1. Windows 데스크톱 또는 Linux 노트북에서 저장소를 새 폴더에 복제해요.
2. 장비에 맞는 셸을 열고 저장소 폴더로 이동해요.
3. Windows 데스크톱은 PowerShell 점검, Linux 노트북은 Bash 점검을 실행해요.

```powershell
Set-ExecutionPolicy -Scope Process Bypass
./scripts/inspect.ps1
./scripts/check-network.ps1
```

Linux 노트북(또는 WSL)에서는:

```bash
bash ./scripts/inspect-linux.sh
bash ./scripts/check-network-linux.sh
```

이 명령은 현재 PowerShell 프로세스에만 실행 정책을 적용해요. 점검 스크립트는 시스템 정보만 화면에 표시하고 파일로 저장하지 않아요. 실행 정책이 조직 정책으로 관리되어 거부되면 우회하지 말고 담당자에게 확인해요.

JSON으로 결과를 받아 다른 도구에서 직접 처리하려면:

```powershell
./scripts/inspect.ps1 -AsJson
./scripts/check-network.ps1 -AsJson
```

전체 순서를 대상 기기 변경 없이 미리 볼 때:

```powershell
./scripts/workflow.ps1 -DryRun
```

드라이런은 단계·수동 작업·예상 막힘만 출력해요. 설치, 최적화, 네트워크 연결, Tailscale 설정은 실행하지 않아요.

## 연결 구조: 1군 Tailscale + 2군 Relay

```text
1군 (주 경로): Tailnet 직접 연결
  Linux 노트북 Orca ── tailnet ──┐
  Android Orca 앱 ──── tailnet ──┤→ Windows 데스크톱 Orca (작업·계정 호스트)
                                  │    └─ WSL Orca 런타임 (실행 백엔드)
2군 (예비): Orca Relay / 페어링 (나가는 443, 호스트 계정 로그인 필요)
```

- 1순위는 Tailscale 직접 연결이에요. `tailscale status`에서 `active; direct`가 이상적이고 `relay`(DERP)도 Tailscale 경로로 동작해요.
- Windows 쪽 WSL Orca 런타임은 `127.0.0.1`에만 열리므로, 노트북은 Windows `tailscale serve`(예: `6800/6801 → 127.0.0.1:<현재 포트>`)를 거쳐 들어와요. Orca 포트는 재시작 때 바뀔 수 있어서(6801→6802 등) 점검 스크립트는 포트를 파라미터로 받아요.
- 모바일은 **Windows 데스크톱 Orca 호스트**에 페어링해요. WSL 호스트에 직접 붙이면 계정·사용량이 `계정 로드 중…`에서 멈출 수 있어요. Tailnet 직접(`--address <tailnet-host>`)을 먼저, Orca Relay(`--relay`)를 예비로 둬요.
- 모바일 제어 연결(ADB)은 1안 Tailscale `<phone-tailnet-ip>:5555`, 2안 같은 Wi-Fi/LAN 직접, 3안 USB 케이블 순서로 써요.
- 모바일 네트워크는 Wi-Fi → USB 테더링 → 모바일 데이터의 Tailscale 순서로 대안을 둬요.
- 호스트마다 휴대폰 페어링은 최신 1개만 남겨요.

## 연결 대안(1안·2안·3안)

각 연결의 기본안·예비안·비상안과 장애 때 넘어가는 순서는 [docs/CONNECTION_ALTERNATIVES.md](docs/CONNECTION_ALTERNATIVES.md)에 정리했어요.

| 연결 | 1안 | 2안 | 3안 |
|---|---|---|---|
| 모바일 Orca | Tailscale 직접 | Orca Relay | — |
| 모바일 ADB | Tailscale `:5555` | 같은 Wi-Fi/LAN 직접(mDNS·TLS 포트·`/24` 스캔) | USB `adb tcpip 5555` |
| 모바일 네트워크 | Wi-Fi | USB 테더링 | 모바일 데이터의 Tailscale |
| 노트북 Orca | Tailscale 직접(`tailscale serve`) | Orca Relay | — |

사용자 설정 방식의 유지 항목(배터리 세이버 끔, Tailscale Always-on VPN, Doze·Data Saver 예외, Boot Keeper, 비공개 DNS 유지)도 같은 문서에 있어요.

## 자연스러운 연결 순서

1. **Windows 데스크톱을 진단하고 최적화해요.** PowerShell 읽기 전용 기준 점검 후 변경 제안만 보고하고, 승인된 안전 항목만 하나씩 적용해요.
2. **데스크톱 네트워크·Tailscale을 확인해요.** `check-network.ps1`로 Tailscale 상태·DNS·NRPT·메트릭·이름 해석을 확인하고, 승인된 항목만 [docs/TAILSCALE_DNS.md](docs/TAILSCALE_DNS.md) 절차로 적용해요.
3. **데스크톱에 Orca를 설치해요.** 공식 설치 경로와 호스트 기능을 확인한 다음 사용자가 직접 설치하고 전용 테스트 작업을 확인해요.
4. **Linux 노트북을 인터넷에 연결하고 진단·최적화해요.** Bash 읽기 전용 기준 점검과 `check-network-linux.sh` 후 승인된 항목만 적용해요. 사용자 파일·문서·앱은 건드리지 않아요.
5. **Linux 노트북에 Orca를 설치하고 데스크톱 작업 호스트에 연결해요.** Orca SSH target/Remote Orca Server 중 확인된 방법으로 tailnet 주소를 통해 연결하고, 재접속과 데스크톱에서 작업이 수행되는지 확인해요.
6. **카카오톡용 문장을 받아 모바일에 보내요.** 데스크톱에서 공식 Android 설치 링크와 연결 설명을 한 문장으로 제공해요. 사용자가 직접 보내고 모바일에 Orca를 설치해요.
7. **모바일 Orca를 데스크톱 작업 환경에 연결해요.** tailnet 직접 연결을 먼저, Relay를 예비로 두고 같은 테스트 작업을 확인해요.
8. **Android 모바일을 USB 테더링으로 연결해요.** Wi-Fi가 없으면 USB 케이블로 USB 테더링을 켜서 데스크톱이 휴대폰 네트워크로 인터넷에 연결되는지 확인하고, Wi-Fi를 끈 상태에서도 모바일 Orca와 테일넷 TCP가 되는지 확인해요.
9. **모바일 제어 연결(ADB)을 확인해요.** 1순위 Tailscale `<phone-tailnet-ip>:5555`, 2순위 같은 Wi-Fi/LAN 직접, 3순위 USB 케이블 순서로 붙어요. USB나 임의 TLS 포트로 붙으면 `adb tcpip 5555`로 고정 포트를 복원하고 `adb shell echo ok`로 응답을 확인해요.
10. **모바일 최적화는 데이터 삭제 없이 진행해요.** 읽기 전용 기준값을 기록한 뒤 리소스 설정·앱 캐시처럼 데이터와 무관한 항목만 항목별 승인을 받아 적용해요. 문서·사진·동영상·다운로드·앱 데이터는 오래된 것이어도 삭제하지 않고, 적용 뒤 사진·문서 목록 해시가 그대로인지 비교해요. 자세한 절차는 [docs/MOBILE_ANDROID.md](docs/MOBILE_ANDROID.md)에 있어요.

## 문서 안내

- [UPGRADE_PLAN.md](UPGRADE_PLAN.md): 업그레이드 계획서(교훈·목표 구조·파일별 변경·검증·원복)
- [docs/NEW_DEVICE.md](docs/NEW_DEVICE.md): 다른 Windows 데스크톱·Linux 노트북·Android 모바일에 적용하는 절차와 설정 예시(`docs/device.example.json`을 `device.local.json`으로 복사, 커밋 금지)
- [docs/TAILSCALE_DNS.md](docs/TAILSCALE_DNS.md): 관리 콘솔 DNS 설정·검증·원복
- [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md): 연결 끊김·재부팅·모바일 계정/알림·DNS 문제 해결 표
- [docs/MOBILE_ANDROID.md](docs/MOBILE_ANDROID.md): Android USB 테더링 연결·ADB 제어 연결·데이터를 지우지 않는 모바일 최적화 절차
- [docs/CONNECTION_ALTERNATIVES.md](docs/CONNECTION_ALTERNATIVES.md): 연결별 1안·2안·3안 대안, 사용자 설정 방식의 연결 유지 항목, 장애 때 대책 순서

## 현재 제공 기능과 다음 구현 단계

현재 실행 스크립트는 Windows/Linux 읽기 전용 사전 점검(`inspect`), 읽기 전용 네트워크·Tailscale 점검(`check-network`), 무변경 드라이런(`workflow.ps1 -DryRun`)이에요. 목표는 Orca를 Windows 데스크톱·Linux 노트북·Android 모바일 모두에 설치하는 것이며, 실제 연결 방식은 버전과 네트워크를 확인한 뒤에 확정해요. 모바일은 USB 테더링 연결, ADB 제어 연결, 사용자 데이터를 지우지 않는 최적화 순서까지 드라이런과 문서에 들어 있어요. 임의 포트 개방, 임의 APK 설치, 앱 제거, 사용자 폴더 정리·문서·사진 삭제는 제공하지 않아요.

현장 실행 기록은 `CHECKLIST.md`에 남겨요. 이 저장소에는 기기 주소, 계정, 비밀번호, 토큰, 개인키를 넣지 마세요.
