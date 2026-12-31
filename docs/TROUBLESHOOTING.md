# 문제 해결 표 (연결·재부팅·Orca)

다른 세션에서 겪은 실패와 조치를 일반화한 표입니다. 먼저 **읽기 전용 점검**으로 원인을 좁히고,
시스템 변경은 영향·원복을 확인한 뒤 **개별 승인** 후에만 합니다. 방화벽·라우터 공개는 하지 않습니다.

## 빠른 판단: 1군 Tailscale → 2군 Relay

1. `check-network.ps1`(Windows) / `check-network-linux.sh`(Linux·WSL)로 현재 상태를 봅니다.
2. `tailscale status`에서 대상 기기가 `active; direct`면 1군 정상, `active; relay "..."`(DERP)면
   Tailscale 경유지만 우회 중, `idle/offline`이면 기기 상태부터 확인합니다.
3. `tailscale serve status`와 현재 Orca 런타임 포트가 맞는지 확인합니다.
4. 1안이 안 되면 2안으로 넘어갑니다. 노트북·모바일 Orca는 Orca Relay, 모바일 ADB는 같은 Wi-Fi/LAN 직접(마지막 LAN IP·mDNS·TLS 포트·`/24` 5555 스캔)입니다.
5. 2안도 안 되면 3안(모바일 ADB는 USB 케이블 `adb tcpip 5555`)으로 넘어갑니다.
6. 3안까지 안 되면 원인과 제한을 기록하고 중단합니다. 공용 포트 개방으로 우회하지 않습니다.
7. 전체 대안표와 유지 설정은 [CONNECTION_ALTERNATIVES.md](CONNECTION_ALTERNATIVES.md)에 있습니다.

## 증상별 표

| 증상 | 원인/배경 | 읽기 전용 확인 | 승인 후 조치 / 원복 |
|---|---|---|---|
| 재부팅 뒤 노트북이 데스크톱에 영구히 안 붙음 | orcad가 포트를 옮겼는데(예: 6801→6802) `tailscale serve` 목표·노트북 주소가 옛 포트에 고정 | `tailscale serve status`, `check-network.ps1`, 현재 Orca 리스너/포트 | serve 목표를 현재 포트로 재지정(예: `--tcp 6801 tcp://127.0.0.1:<현재포트>`), 이전 목표 기록 후 원복. 자동 추적 타이머가 있으면 그 상태도 확인 |
| 부팅 뒤 WSL/Orca가 안 뜸(간헐적) | 부팅 직후 Orca가 WSL 호스트를 한 번도 안 띄우고 재시도 안 함, WSL interop 사망 | `wsl -l -v`, Orca 실행 여부, WSL 안 `tasklist` 왕복, orcad 포트·로그(현장 확인) | WSL keeper·Orca WSL 부팅 와치독(현장 확인). 자동 복구가 없으면 Orca 설정에서 WSL 호스트 연결을 수동 확인 |
| `03:02` 등 Windows 종료 뒤 연결 끊김 | 종료로 WSL·Tailscale·Orca가 함께 죽음 | Windows 이벤트(종료 1074/6006/6005), `tailscale status`, `check-network.ps1` | 재부팅 뒤 점검부터 다시 실행. 종료 원인을 기록하고, 같은 끊김이 반복되면 포트·serve·자동 재연결 상태를 확인 |
| 재부팅 후 창이 최상위(topmost)로 떠서 방해 | 부팅 배치 설정에 `topmost: true` | 부팅 배치 설정 파일에서 topmost 값 확인(읽기만) | 설정에서 topmost 제거(승인 후). 원복: 이전 배치 설정으로 복원 |
| WSL Orca가 `unauthorized`로 끊김 | 데스크톱 readiness/관리용 페어링 코드를 노트북이 재사용 | Orca 연결 상태·기기 목록·로그에서 `unauthorized` 확인 | 새 전용 페어링 오퍼로 다시 연결. 노트북·휴대폰은 관리 코드를 재사용하지 않음 |
| 모바일이 WSL 호스트에 직접 붙어 계정·사용량이 `계정 로드 중…`에서 멈춤 | WSL 관리형 orcad가 `accounts.list`/`subscribe`를 `accounts_managed_by_desktop`으로 거부 | 모바일 페어링 대상이 WSL인지 데스크톱 Orca인지 확인, `orca account list --json`(현장 확인) | 모바일을 Windows 데스크톱 Orca 호스트에 다시 페어링. 현장에 사용량 브리지가 있으면 상태만 확인(자동 적용은 범위 밖) |
| 모바일로 같은 보고가 2번 옴 | 노트북이 데스크톱 WSL 세션을 미러링하며 같은 휴대폰 토큰으로 푸시를 한 번 더 보냄(실행 호스트 push coverage 응답 실패 시) | 노트북 `orca-devices.json`의 휴대폰 행 `pushRegistration`과 WSL `desktop_link.phones.push_phones`, 노트북 실행기 환경 | 푸시 발신 호스트를 데스크톱 WSL 1곳만 둔다: 노트북 `orca-launch`에 `ORCA_MOBILE_PUSH_MODE=disabled`(기본값), 노트북 휴대폰 행의 `pushRegistration` 제거, `relayed-phone-servers.json`은 `[]`. 호스트마다 최신 휴대폰 페어링 1개 유지, `… via <기기>` 위임 행은 revoke 금지 |
| 안드로이드 Tailscale에서 TSMP ping은 되는데 TCP 연결이 모두 시간 초과 | 1.106.x Android 데이터 경로 회귀(예: tailscale/tailscale#22925) | 폰에서 PC 포트·PC에서 폰 포트 `nc`로 TCP 확인, 같은 시각 LAN 경로 정상인지 비교 | 앱 완전 삭제 후 1.104.7 설치·재로그인, 폰 비공개 DNS와 tailnet MagicDNS/DNS 설정이 그대로인지 확인. 원복: 최신 버전 재설치 |
| USB 테더링을 켰는데 데스크톱이 인터넷에 안 됨 | 충전 전용 케이블, 휴대폰의 USB 테더링 꺼짐, 데이터 허용 안 됨 | `adb devices`·Windows 네트워크 어댑터·`ip route` 읽기 전용 확인 | 충전 전용이 아닌 데이터 케이블로 바꾸고 사용자가 휴대폰 설정에서 USB 테더링을 켬. 해결 전에는 모바일 연결 단계를 보류 |
| 재부팅 뒤 모바일 ADB `5555`가 안 붙음 | Android가 재부팅 때 `service.adb.tcp.port`·무선 디버깅을 지움 | 휴대폰 USB 디버깅·무선 디버깅 상태, `adb devices`, mDNS/TLS 포트 확인 | USB 케이블로 한 번 연결해 `adb tcpip 5555` 실행 또는 신뢰한 Wi-Fi에서 무선 디버깅을 켜고 TLS 포트에 붙은 뒤 `adb tcpip 5555`로 승격. USB·신뢰 Wi-Fi 없이 모바일 데이터만으로 재부팅하면 자동 복구 불가(제한) |
| Wi-Fi를 끄면 모바일 ADB가 끊김 | Wi-Fi를 끄면 `adb_wifi_enabled`가 0으로 바뀌는 기기 | `settings get global adb_wifi_enabled` 읽기 | USB 케이블로 한 번 연결해 `adb tcpip 5555`로 복구. 이미 연결된 ADB는 Wi-Fi를 꺼도 유지되는지 확인 |
| `adb devices`에 `unauthorized`·`offline` 표시 | 휴대폰의 USB 디버깅 허용 팝업 미확인, 응답 없는 TCP 연결 | `adb devices`, 같은 시각 USB 연결 상태 확인 | 사용자가 휴대폰의 "USB 디버깅 허용"을 누름. 응답 없는 TCP는 끊고 다음 경로(Tailscale→LAN→USB)로 시도. 기존 PC 키·페어링은 삭제하지 않음 |
| `adb` 명령을 찾을 수 없음 / `adb devices`가 비어 있음 | platform-tools 미설치, 다른 ADB 프로그램이 5037 포트 사용, 멈춘 ADB 서버 | `adb version`, `adb devices`, 포트 5037 사용 프로세스 확인 | 공식 Android platform-tools 설치 여부만 확인하고 없으면 사용자 승인 뒤 설치. 멈춘 ADB 서버는 승인 뒤 재시작. 임의의 다른 프로그램이나 앱 설치는 하지 않음 |
| USB 테더링을 끈 뒤 데스크톱 인터넷이 안 됨 | 기본 경로가 테더링 어댑터에 남음 | 데스크톱 네트워크 어댑터·기본 경로 읽기 전용 확인 | USB 케이블을 다시 연결하거나 원래 Wi-Fi/이더넷을 다시 연결. 테더링은 작업이 끝나면 끄고 원래 네트워크 복귀를 확인 |
| 모바일 최적화에서 공간을 더 비우고 싶음 | 데이터 삭제 요구 | 저장소·캐시 크기 읽기 | 이 워크플로에서는 문서·사진·동영상·다운로드·앱 데이터를 삭제하지 않음. 승인된 리소스 설정과 앱 캐시 정리(`pm trim-caches`)만 적용하고, 데이터 삭제는 별도 사용자 결정·도구로 분리 |
| 업무 중에도 휴대폰 알림이 옴 | 알림 필터가 항상 알림으로 바뀜 | 휴대폰 푸시 등록 필터 확인 | 사용자 확정 설정 `onlyWhenDesktopAway: true` 유지. 변경은 사용자 확인 후 |
| 노트북 잠금화면·절전에서 연결 끊김, 화면 어두움 | 덮개 닫기·유휴 절전·디밍 정책 | 전원/덮개/디밍 설정 읽기 | AC 전원 시 덮개 닫기 무시 등은 승인 후. 원복: 이전 전원 설정 기록 복원 |
| 모바일 Relay가 꺼짐(`Signed out`) | Linux Orca 실행기의 키링 백엔드가 실행마다 달라 저장 세션을 못 풂 | `orca auth status`, 실행기 스크립트의 `--password-store` | 실행기를 `--password-store=kwallet6` 등으로 고정, `orca auth login`으로 재로그인 후 `orca pair --mobile --relay` 재확인 |
| 모바일 ADB 1안(Tailscale)이 느리거나 불안정함 | Wi-Fi·테더링 상태, Tailscale 경로 변경 | `tailscale status`, `adb shell echo ok` | 2안 같은 Wi-Fi/LAN 직접(마지막 LAN IP·mDNS·TLS) → 3안 USB 순서. 연결되면 `adb tcpip 5555`로 고정 포트 승격 |
| 재부팅 후 모바일이 자동으로 연결되지 않음 | Boot Keeper·Always-on VPN·Doze/Data Saver 예외 누락, 배터리 세이버 켜짐 | `adb shell settings get global adb_wifi_enabled`, `low_power`, VPN 앱, Doze·Data Saver 예외 읽기 | 승인 후 사용자 설정 방식(배터리 세이버 끔, Tailscale Always-on VPN, 예외 화이트리스트, Boot Keeper) 확인. USB·신뢰 Wi-Fi 없이 모바일 데이터만으로 재부팅하면 자동 복구 불가(제한) |
| WSL DNS가 Windows와 다름 | WSL은 자체 `resolv.conf`(프록시 `10.255.255.254`)를 쓰고 Windows Tailnet 경로 상속 | `wsl.exe -e cat /etc/resolv.conf`, `ip route`의 `100.x`, `check-network.ps1` | Windows Tailscale DNS/MagicDNS 확인. `/etc/resolv.conf` 직접 수정은 승인 후 |
| Tailscale 피어가 `relay "..."`(DERP)로 표시 | NAT/방화벽으로 직접 연결 실패 | `tailscale status`, `tailscale ping <기기>` | direct가 되도록 네트워크 환경 확인. 불안정하면 2군 Relay 사용. 포트 개방 금지 |
| Orca 포트가 환경마다 다름(6800/6801/6802/6768 등) | 호스트·버전·재시작 때 포트 이동 | `check-network.ps1 -ProbeHost <host> -OrcaPort <port>`, `tailscale serve status` | 포트를 고정 가정하지 말고 파라미터로 확인. serve 목표·페어링 주소를 현재 포트에 맞춤 |
| MagicDNS 이름이 안 풀림 | Tailscale DNS 꺼짐, 리졸버/Override/MagicDNS 누락, NRPT·메트릭 문제 | `check-network.ps1`의 `[WARN]/[FAIL]` | `docs/TAILSCALE_DNS.md` 절차대로 승인 후 수정 |

## 현장 확인 표시가 필요한 항목

아래는 이 저장소 점검 스크립트가 자동으로 판정하지 않고, 기기에서 직접 확인해야 합니다.

- Windows 데스크톱 ↔ Linux 노트북 Orca 실제 연결 UI/경로(버전별 Remote Orca Server/SSH target)
- Android에서 데스크톱 호스트로 페어링하는 실제 UI 절차
- Android USB 테더링·ADB `5555` 복구의 기기별 동작(USB 데이터 케이블·USB 디버깅 허용 팝업 필요)
- WSL keeper·Orca WSL 부팅 와치독·serve 자동 추적 타이머의 설치·동작 상태
- 모바일 사용량 브리지 적용 여부(현장 도구에 따라 다름)
- 실제 저사양 노트북에서의 실행 시간·자원 사용량

## 중단 조건

- 사용자 파일·문서·사진·앱을 읽거나 바꾸거나 삭제해야만 진행 가능한 경우
- 공식 Orca/Tailscale 지원·배포처를 확인하지 못한 경우
- 인터넷 전체에 원격 포트를 공개해야 하는 경우
- 승인되지 않은 관리자 권한·시스템 변경이 필요한 경우
