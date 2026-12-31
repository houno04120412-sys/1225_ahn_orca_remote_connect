# 새 기기에 적용하는 가이드

다른 **Windows 데스크톱(PowerShell 5.1)**, **저사양 Linux 노트북(Bash)**, **Android 모바일**에
이 워크플로를 바로 적용하는 순서입니다. 실제 주소·계정·토큰은 저장소에 넣지 않고,
`docs/device.example.json`을 복사한 `device.local.json`(커밋 금지)에만 적습니다.

## 0. 설정값 준비(로컬 전용)

```bash
cp docs/device.example.json device.local.json
```

`device.local.json`의 자리표시자를 실제 값으로 채웁니다. `.gitignore`에 있어 커밋되지 않습니다.
스크립트에는 값을 직접 넘깁니다.

| 값 | 예시(자리표시자) | 쓰는 곳 |
|---|---|---|
| 데스크톱 tailnet 호스트 | `<desktop-tailnet-host>` | `check-network.ps1 -ProbeHost`, Orca 연결 |
| 데스크톱 Orca 호스트 포트 | `6768`(환경마다 다름, 현장 확인) | `-OrcaPort` |
| WSL Orca 런타임 포트 | `6801`→재시작 시 `6802` 등 변동 가능 | `tailscale serve status`, `check-network.ps1` |
| 노트북 tailnet 호스트 | `<laptop-tailnet-host>` | 노트북 확인 |
| 테일넷 도메인 | `<tailnet>.ts.net` | MagicDNS 확인 |
| 전역 리졸버 | `8.8.8.8`, `8.8.4.4`, `1.1.1.1`, `1.0.0.1` | 콘솔 DNS 확인 |

## 공통 흐름

**사전 점검(읽기 전용) → 승인 → 적용(사람이 직접) → 검증(읽기 전용) → 원복 준비**

모든 변경은 영향·원복 방법을 먼저 보여 주고 개별 승인을 받은 뒤에만 진행합니다.
첫 실행은 파일을 만들지 않고 시스템을 바꾸지 않습니다.

## 1. Windows 데스크톱(작업·계정 호스트)

1. 저장소를 복제하고 PowerShell에서:
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass
   ./scripts/inspect.ps1
   ./scripts/check-network.ps1
   ./scripts/workflow.ps1 -DryRun
   ```
2. `check-network.ps1` 결과를 보고 필요한 항목만 `docs/TAILSCALE_DNS.md` 절차로 승인 후 적용합니다.
   Tailscale 설치·로그인은 공식 설치 경로로 사용자가 직접 합니다.
3. `./scripts/check-network.ps1`를 다시 실행해 Tailscale 실행·DNS·리졸버·NRPT·메트릭·이름 해석이
   `[OK]`인지 확인합니다.
4. 공식 Orca를 설치하고 데스크톱 Orca를 작업·계정 호스트로 엽니다.
   WSL을 실행 백엔드로 쓸 경우, WSL Orca 런타임 포트가 바뀌면 Windows 쪽 `tailscale serve` 목표를
   현재 포트로 맞춥니다(예: `6800/6801 → 127.0.0.1:<현재 포트>`). 변경 전 `tailscale serve status`를 기록하고
   승인 후 적용합니다.
5. 다른 기기 페어링은 **기기별 전용 오퍼**로 합니다. 데스크톱 readiness/관리용 페어링 코드를
   노트북·휴대폰이 재사용하지 않습니다.
   ```powershell
   orca pair --address <desktop-tailnet-host>
   orca pair --mobile --address <desktop-tailnet-host>   # 모바일: tailnet 1군
   orca pair --mobile --relay                            # 모바일: Relay 2군 예비(호스트 계정 로그인 필요)
   ```
   (Orca 버전·UI에 따라 명령·메뉴 이름이 다를 수 있으므로 **현장 확인**합니다.)

## 2. Linux 노트북(원격 제어·모니터링)

1. 저장소를 복제하고 Bash에서:
   ```bash
   bash ./scripts/inspect-linux.sh
   bash ./scripts/check-network-linux.sh
   ```
2. 결과를 보고 승인된 항목만 적용합니다. Tailscale 공식 패키지/앱으로 로그인하고,
   `check-network-linux.sh`를 다시 실행해 DNS·`100.x` 경로를 확인합니다.
3. 공식 Orca를 설치하고 데스크톱 호스트에 tailnet 주소로 연결합니다.
   - 노트북이 데스크톱 WSL 런타임에 붙는 경우: Windows 쪽 `tailscale serve`가 현재 런타임 포트를
     가리키는지 먼저 확인합니다.
   - 노트북은 자기 전용 페어링(`orca pair --address <desktop-tailnet-host>`)을 사용합니다.
4. Orca 계정으로 Relay를 예비로 쓸 거라면 Linux 실행기가 `--password-store=kwallet6`처럼
   키링 백엔드를 고정하는지 확인합니다(백엔드가 바뀌면 `Signed out`이 되어 Relay가 꺼짐).
5. 전용 테스트 폴더로 세션 시작·끊김·재접속을 확인합니다. 무거운 빌드·프로젝트 복사본은 만들지 않습니다.

## 3. Android 모바일

자세한 절차는 [MOBILE_ANDROID.md](MOBILE_ANDROID.md)를 보고, 연결별 1안·2안·3안 대안과 유지 설정은 [CONNECTION_ALTERNATIVES.md](CONNECTION_ALTERNATIVES.md)를 봅니다.

1. 데스크톱에서 확인한 공식 Android 설치 링크와 짧은 설명만 사용합니다(추측 링크 금지).
2. 모바일에도 Tailscale을 설치·로그인해 같은 tailnet에 둡니다(1군).
3. 모바일 Orca는 **Windows 데스크톱 Orca 호스트**에 페어링합니다.
   - WSL 호스트에 직접 붙이면 계정·사용량이 `계정 로드 중…`에서 멈출 수 있습니다.
   - 1군: `orca pair --mobile --address <desktop-tailnet-host>`(같은 tailnet).
   - 2군 예비: `orca pair --mobile --relay`(호스트 Orca가 계정에 로그인돼 있을 때, 나가는 443만 사용).
4. **USB 테더링 연결:** Android를 USB 데이터 케이블로 데스크톱에 연결하고 사용자가 휴대폰에서
   USB 테더링을 켭니다. 데스크톱이 휴대폰 네트워크로 인터넷에 연결되는지 확인하고, Wi-Fi를 끈 상태에서도
   데스크톱 ↔ 모바일 테일넷 TCP와 Orca 작업 전달이 되는지 확인합니다.
5. **모바일 제어 연결(ADB):** 1안 Tailscale `<phone-tailnet-ip>:5555`, 2안 같은 Wi-Fi/LAN 직접
   (마지막 LAN IP·mDNS·TLS 포트 탐색·`/24` 5555 스캔), 3안 USB 케이블 순서로 붙습니다.
   USB나 무작위 TLS 포트로 붙으면 사용자가 USB 디버깅을 허용한 뒤 `adb tcpip 5555`로 고정 포트를 복원하고
   `adb shell echo ok`로 응답을 확인합니다.
6. **모바일 최적화(데이터 삭제 금지):** 읽기 전용 기준값을 기록하고 데이터와 무관한 리소스 설정·앱 캐시(`pm trim-caches`)만
   항목별 승인 후 적용합니다. **문서·사진·동영상·다운로드·앱 데이터는 오래된 것이어도 절대 삭제하지 않습니다.**
   적용 뒤 사진·문서 목록 해시와 가시성·키보드·접근성·단축어·비공개 DNS·VPN·ADB·배터리/Doze 예외 값이 그대로인지 비교합니다.
7. **끊김 예방 설정(사용자 설정 방식):** 배터리 세이버 끔, Tailscale Always-on VPN(lockdown 끔),
   Doze·백그라운드·Data Saver 예외(Tailscale·Orca·단축어 앱·Boot Keeper), Boot Keeper가 부팅 후·15분마다
   `adb_wifi_enabled=1`, 비공개 DNS 유지, 충전 중 화면 유지 끔. Wi-Fi를 끄면 `adb_wifi_enabled`가 0이 될 수 있고
   USB·신뢰 Wi-Fi 없이 모바일 데이터만으로 재부팅하면 자동 복구가 안 된다는 제한을 기록합니다.
8. 호스트마다 휴대폰 페어링은 최신 1개만 남깁니다. 오래된 항목은
   `orca pair devices`로 확인한 뒤, 데스크톱 앱 기기(`Runtime …` 등)가 아닌지 확인하고
   `orca pair revoke <id>`로 정리합니다. `… via <기기>` 위임 행은 함부로 지우지 않습니다.
9. 알림 설정은 사용자 확정대로 `onlyWhenDesktopAway: true`(데스크톱·노트북을 3분 이상 안 쓰거나
   잠금일 때만)를 유지합니다. 바꾸려면 사용자 확인이 필요합니다.

## 4. 검증 체크리스트

- [ ] 데스크톱 `check-network.ps1`에서 Tailscale·DNS·NRPT·메트릭·이름 해석 `[OK]`
- [ ] 노트북 `check-network-linux.sh`에서 DNS·`100.x` 경로 확인
- [ ] 모바일↔데스크톱 Tailscale 직접 응답 확인(느리거나 relay면 2군 Relay 확인)
- [ ] 전용 테스트 작업으로 노트북·모바일에서 조작 → 작업은 데스크톱에서 실행/저장
- [ ] 데스크톱/노트북 재부팅 뒤 재연결 확인(Orca 포트 변경·serve 목표 포함)
- [ ] 모바일 계정·사용량 표시 정상, 중복 알림 없음
- [ ] Android USB 테더링 연결과 Wi-Fi를 끈 상태의 테일넷 TCP 확인
- [ ] 모바일 제어 연결(ADB `5555`)을 Tailscale → LAN → USB 순서로 확인
- [ ] 모바일 최적화 뒤 문서·사진 등 사용자 데이터 삭제 0건, 목록 해시 동일
- [ ] 연결 끊김 시 2군 Relay 또는 기존 경로로 복구 가능

## 5. 원복 방법

- Tailscale DNS: `docs/TAILSCALE_DNS.md`의 원복 절차.
- Tailscale serve 목표: 변경 전 `tailscale serve status` 기록값으로 되돌립니다.
- 페어링: `orca pair devices`로 ID 확인 후 `orca pair revoke <id>`(데스크톱 앱 기기는 제외).
- 모바일 설정: 끈 리소스 설정은 적용 전 기록한 이전 값으로 되돌리고, USB 테더링·무선 디버깅은 사용자가 휴대폰 설정에서 끕니다. ADB 키·페어링은 삭제하지 않습니다.
- Orca/Tailscale 설치 제거는 OS 설정에서 사용자 승인 후 진행합니다.
- 저장소 변경: `git revert <커밋>`.

## 하지 않을 것

- 사용자 파일·문서·사진·앱 열람·수정·삭제(오래된 파일 격리 후 삭제 포함)
- 방화벽 규칙 변경, 라우터 포트 공개, 보안 설정 완화
- 비밀값(토큰·키·계정·개인 IP·호스트명) 커밋
- 승인 없는 자동 설치·설정 변경, `pm clear` 같은 앱 데이터 초기화
