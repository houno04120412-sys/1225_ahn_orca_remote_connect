# 연결 대안(1안·2안·3안)과 장애 대책

기본은 1안이고, 실패하면 다음 번호로 넘어가요. 각 안은 **읽기 전용 확인 → 승인 → 적용** 순서로만 바꾸고, 사용자 데이터는 삭제하지 않아요.
실제 주소·기기 이름·계정·토큰은 적지 않고 자리표시자만 씁니다.

## 1. 연결별 대안 선택표

| 연결 | 1안(기본) | 2안(예비) | 3안(비상) |
|---|---|---|---|
| 모바일 Orca 제어 | Tailscale 직접: `orca pair --mobile --address <desktop-tailnet-host>` | Orca Relay: `orca pair --mobile --relay`(호스트 Orca가 계정에 로그인돼 있을 때, 나가는 443) | 임의의 다른 경로를 만들지 않고 중단·보고 |
| 모바일 제어 연결(ADB) | Tailscale `<phone-tailnet-ip>:5555` | 같은 Wi-Fi/LAN 직접 `<phone-lan-ip>:5555` — 마지막 LAN IP, mDNS `_adb._tcp`·`_adb-tls-connect._tcp`, TLS 포트 탐색, 로컬 `/24`의 5555 스캔 | USB 데이터 케이블 연결 후 `adb tcpip 5555` |
| 모바일 네트워크 | Wi-Fi | USB 테더링(USB 데이터 케이블 + 휴대폰 설정) | 모바일 데이터의 Tailscale |
| 노트북 Orca 제어 | Tailscale 직접(Windows `tailscale serve`가 현재 WSL Orca 포트를 가리킴) | Orca Relay(Linux 실행기 `--password-store` 키링 고정, Orca 계정 로그인) | — |
| 모바일 Orca 호스트 | Windows 데스크톱 Orca 호스트에 페어링 | — | WSL 호스트 직접 페어링은 계정·사용량이 멈출 수 있어 쓰지 않음 |

- 모바일 ADB는 60초마다 Tailscale 온라인 휴대폰 IP와 무선 디버깅 TLS 포트를 다시 찾아 IP·포트가 바뀌어도 재연결해요.
- 연결마다 `adb shell echo ok`로 응답을 확인하고, 응답이 없는 TCP 연결은 끊은 뒤 다음 안으로 넘어가요. ADB 서버 연결은 하나만 유지해요.
- USB나 무작위 TLS 포트로 붙으면 `adb tcpip 5555`로 고정 포트를 승격해요.
- 호스트마다 휴대폰 페어링은 최신 1개만 유지하고, `… via <기기>` 위임 행은 지우지 않아요.

## 2. 모바일 연결 유지 설정(사용자 설정 방식)

연결이 재부팅·잠금·네트워크 전환에서도 유지되도록 휴대폰에 적용해 둔 설정 방식이에요. 값은 기기·버전에 따라 현장에서 확인하고, 승인된 항목만 바꿔요.

- 배터리 세이버 끔(`low_power=0`).
- Always-on VPN: Tailscale 앱(`com.tailscale.ipn`), lockdown은 꺼 둠(다른 경로를 막지 않음).
- Doze·백그라운드 실행·Data Saver 예외: Tailscale, Orca, 단축어 앱(Expand 등), 부팅 후 무선 디버깅을 다시 켜는 Boot Keeper.
- Boot Keeper: 부팅 완료 때와 15분마다 `adb_wifi_enabled=1`을 다시 켜 무선 디버깅 복구를 도와줘요.
- ADB 감시기: 15초마다 연결 확인, 응답 없는 연결은 끊고 다음 안으로 전환, 60초마다 TLS 포트 재탐색.
- 비공개 DNS 설정은 그대로 유지하고, 연결·ADB 때문에 임의로 바꾸지 않아요.
- 충전 중 화면 유지(`stay_on_while_plugged_in`)는 연결 유지에 필요하지 않아 꺼 둬요.
- 알림 설정 `onlyWhenDesktopAway: true`는 그대로 유지해요.

## 3. 장애 때 대책 순서

1. 1안부터 읽기 전용으로 확인해요. 예: `tailscale status`, `tailscale ping <기기>`, `adb shell echo ok`, Orca 테스트 작업 응답.
2. 1안이 실패하면 응답 없는 연결을 끊고 2안으로 넘어가요.
3. 2안도 실패하면 3안(USB)으로 넘어가 `adb tcpip 5555`를 실행해요.
4. 3안까지 안 되면 데이터·문서·사진을 지우거나 앱을 초기화하지 않고 멈춰서 원인과 제한을 기록해요.
5. 모바일 Relay가 `Signed out`이면 Linux 실행기의 키링 백엔드를 고정하고 재로그인한 뒤 모바일 Relay를 다시 확인해요.
6. 모바일이 WSL 호스트에 붙어 계정·사용량이 멈추면 Windows 데스크톱 Orca 호스트로 다시 페어링해요.
7. Wi-Fi를 끄면 `adb_wifi_enabled`가 0이 되는 기기가 있어요. USB나 신뢰한 Wi-Fi 없이 모바일 데이터만으로 재부팅하면 자동 복구가 안 된다는 제한을 기록하고, USB 한 번 또는 신뢰 Wi-Fi에서 무선 디버깅을 켜서 복구해요.
