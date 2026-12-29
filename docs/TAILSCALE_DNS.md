# Tailscale DNS 설정·검증 절차

1군 Tailscale 경로에서 MagicDNS 이름(`<기기>.<tailnet>.ts.net`)과 일반 인터넷 이름 해석이
모두 안정적으로 동작하게 맞추는 절차입니다. **스크립트는 읽기 전용 점검만 하고, 설정은 사람이
승인한 뒤 직접 바꿉니다.**

## 안전 원칙

- 먼저 `scripts/check-network.ps1`(Windows) 또는 `scripts/check-network-linux.sh`(Linux/WSL)로
  현재 상태를 읽기만 합니다.
- 설정을 바꾸기 전에 현재 값(관리 콘솔의 DNS 화면, 기기의 DNS/메트릭 값)을 적어 둡니다.
- 콘솔·기기 설정 변경은 영향과 원복 방법을 확인하고 **개별 승인**을 받은 뒤에만 합니다.
- 방화벽·라우터 포트를 공개하지 않습니다. 비밀값·계정·실제 IP는 저장소에 적지 않습니다.

## 1. Tailscale 관리 콘솔 목표 상태

관리 콘솔의 **DNS** 화면에서 아래 상태를 만듭니다. (관리자 작업이므로 사람이 직접 합니다.)

| 항목 | 목표 값 |
|---|---|
| Global nameservers | `8.8.8.8`, `8.8.4.4`, `1.1.1.1`, `1.0.0.1` (IPv6는 콘솔이 자동 추가) |
| Override DNS servers | 켜짐 — ISP 시스템 DNS 대신 위 리졸버를 사용 |
| MagicDNS | 켜짐 — 테일넷 접미사(`<tailnet>.ts.net`) 발급 |
| Split DNS | 테일넷 도메인(`ts.net`)만 해당. 일반 도메인을 다른 DNS로 보내지 않음 |
| 기기별 DNS | 각 기기 Tailscale 앱에서 DNS 사용(`accept-dns`) 켜짐 |

현재 확인된 사례: 전역 리졸버에 위 4개 IPv4(+IPv6)가 있고, Split DNS는 `ts.net`만,
시스템 DNS(ISP)는 Override로 쓰지 않는 상태입니다. 다른 기기에도 같은 값을 재현합니다.

## 2. Windows(PowerShell 5.1) 읽기 전용 검증

```powershell
Set-ExecutionPolicy -Scope Process Bypass
./scripts/check-network.ps1
# 다른 도구에서 처리할 때:
./scripts/check-network.ps1 -AsJson
# 이름 해석·WSL 확인을 건너뛸 때(빠른 점검):
./scripts/check-network.ps1 -SkipResolve -SkipWsl
# 데스크톱 Orca 포트 도달까지 확인할 때(예시 포트):
./scripts/check-network.ps1 -ProbeHost <desktop-tailnet-host> -OrcaPort 6768
```

`check-network.ps1`가 읽는 항목과 기대값:

| 확인 항목 | 기대값 | 사용하는 명령 |
|---|---|---|
| Tailscale 실행·피어 | 실행 중, 대상 기기 `active`(direct 우선) | `tailscale status` |
| Tailscale DNS | `Tailscale DNS: enabled`, `MagicDNS: enabled` | `tailscale dns status` |
| 전역 리졸버 | `8.8.8.8`, `8.8.4.4`, `1.1.1.1`, `1.0.0.1` 포함 | `tailscale dns status` |
| Tailscale serve | 예: `6800-><런타임포트>, 6801-><런타임포트>` | `tailscale serve status` |
| 어댑터 DNS | Tailscale 어댑터에 `100.100.100.100` | `Get-DnsClientServerAddress` |
| NRPT | `.`(전체) → `100.100.100.100` 규칙 | `Get-DnsClientNrptRule` |
| 인터페이스 메트릭 | Tailscale(예: 5) < 다른 인터페이스(예: 25) | `Get-NetIPInterface` |
| 이름 해석 | `100.100.100.100`, `8.8.8.8`, `1.1.1.1` 모두 성공 | `Resolve-DnsName` |
| WSL DNS | nameserver 존재(프록시 `10.255.255.254` 가능), search에 테일넷 접미사 | `wsl.exe -e cat /etc/resolv.conf` |

출력의 `[OK]`, `[WARN]`, `[FAIL]`, `[INFO]`와 `next:` 안내를 읽고, `WARN/FAIL`만 조치합니다.
스크립트는 파일을 만들지 않고(`Output file created: no`), 시스템을 바꾸지 않습니다(`System changes: no`).

## 3. Linux 노트북·WSL 읽기 전용 검증

```bash
bash ./scripts/check-network-linux.sh
# 호스트 Orca 포트까지 확인(예시):
bash ./scripts/check-network-linux.sh --probe-host <desktop-tailnet-host> --orca-port 6768
```

| 확인 항목 | 기대값 |
|---|---|
| Tailscale CLI | 노트북은 `present`, WSL은 `absent`여도 Windows 경로 상속 |
| Tailscale DNS | CLI가 있으면 enabled·MagicDNS enabled, 필수 리졸버 포함 |
| `/etc/resolv.conf` | nameserver 존재, search에 `*.ts.net` 접미사 |
| Tailnet 경로 | `ip route`에 `100.x` 경로 존재 (WSL은 Windows 미러링 경로) |
| WSL 여부 | WSL은 프록시 nameserver(`10.255.255.254`)를 쓰는 것이 정상 |

WSL에서 `tailscale` 명령이 없어도 Windows 호스트의 Tailnet 경로(`100.x`, `100.100.100.100`)를
상속하므로, WSL은 Windows에서 `check-network.ps1`를 함께 확인합니다.

## 4. 기대값과 다를 때 진단·조치

| 증상 | 읽기 전용 확인 | 승인 후 조치 |
|---|---|---|
| `Tailscale DNS: enabled`가 아님 | `tailscale dns status`, `check-network.ps1` | 기기 Tailscale 앱에서 DNS 사용 켜기. 콘솔 Override/MagicDNS 확인 |
| 필수 리졸버 누락 | `tailscale dns status`의 Resolvers 목록 | 콘솔 Global nameservers에 4개 추가, Override 켜기 |
| 어댑터 DNS에 `100.100.100.100` 없음 | `Get-DnsClientServerAddress` | 먼저 Tailscale DNS 사용 여부 확인. 수동 어댑터 DNS 변경은 승인 후 |
| NRPT `.` 규칙 없음 | `Get-DnsClientNrptRule` | Tailscale DNS 사용 확인. 수동 NRPT 추가는 승인 후 |
| 메트릭 순서 반대 | `Get-NetIPInterface -AddressFamily IPv4` | 승인 후 메트릭 조정, 이전 값 기록 |
| `Resolve-DnsName` 실패 | `check-network.ps1`의 Resolve 결과 | DNS/인터넷 연결 확인, 설정 변경은 승인 후 |
| WSL search에 테일넷 접미사 없음 | `wsl.exe -e cat /etc/resolv.conf`, `ip route` | Windows Tailscale DNS/MagicDNS 확인, WSL 재시작은 승인 후 |
| MagicDNS 이름이 안 풀림 | `tailscale status`, `tailscale ping <기기>` | 대상 기기 온라인·같은 tailnet 확인, 필요하면 2군 Relay 사용 |

## 5. 원복 방법

- 콘솔: **Override DNS servers** 끄기, **MagicDNS** 끄기, 추가한 Global nameservers 제거(변경 전 기록값으로 복원).
- 기기: Tailscale 앱에서 DNS 사용(`accept-dns`) 끄기.
- Windows 메트릭을 바꿨다면 기록해 둔 이전 값으로 되돌립니다.
- 점검 스크립트는 아무것도 바꾸지 않으므로 원복할 것이 없습니다.

## 6. 승인 게이트 예시

> 변경 전 값: (콘솔 DNS 화면 / 기기 DNS·메트릭 기록)
> 변경할 항목: (예: Override DNS servers 켜기)
> 영향: 모든 도메인 이름 해석이 Tailscale DNS를 거침. 원복: Override 끄기.
> 진행할까요? (승인 후 사람이 직접 적용)
