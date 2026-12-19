# Agent 보안 및 모니터링 환경 구성 문서

## 1. 프로젝트 개요

Ubuntu 컨테이너에서 서버 보안 설정을 구성하고, Python 애플리케이션의 상태를 Bash 스크립트로 자동 관제하는 실습이다.

### 주요 목표

- SSH 포트 변경 및 Root 원격 로그인 차단
- UFW를 이용한 인바운드 포트 제한
- 계정·그룹·ACL을 이용한 접근 권한 분리
- 환경 변수 및 API 키 파일 구성
- 일반 계정으로 Python 앱 실행
- 시스템 상태 수집 및 로그 기록
- cron을 이용한 매분 자동 실행

## 2. 실습 환경

| 항목 | 구성 |
|---|---|
| 호스트 OS | macOS |
| 가상 환경 | Docker Desktop |
| 컨테이너 이름 | agent-b4-1 |
| Linux 배포판 | Ubuntu 22.04 |
| SSH 포트 | 20022/tcp |
| 앱 포트 | 15034/tcp |
| 방화벽 | UFW |
| 앱 실행 언어 | Python 3 |
| 관제 스크립트 | Bash |
| 자동 실행 | cron |
| 편집 환경 | VS Code |

## 3. 저장소 구조

```text
repository_B4_1/
├── README.md
├── B4_1_report.md
├── agent_app.py
├── monitor.sh
└── evidence/
    ├── SSH 설정 증거
    ├── UFW 설정 증거
    ├── 계정 및 ACL 증거
    ├── 앱 실행 증거
    └── cron 및 로그 증거
```

| 파일 | 역할 |
|---|---|
| README.md | 프로젝트 구성 및 실행 방법 |
| B4_1_report.md | 요구사항 수행 내역서 |
| agent_app.py | Python 애플리케이션 |
| monitor.sh | 시스템 관제 및 로그 기록 |
| evidence/ | 실습 증거 이미지 |

## 4. 서버 보안 설정

### 4.1 SSH 설정

SSH 추가 설정 파일을 작성하였다.

```text
/etc/ssh/sshd_config.d/00-agent-hardening.conf
```

설정 내용

```text
Port 20022
PermitRootLogin no
```

설정값과 서비스 상태 확인 명령어

```bash
/usr/sbin/sshd -t
/usr/sbin/sshd -T | grep -E '^(port|permitrootlogin) '
service ssh start
ss -tulnp | grep sshd
```

확인 항목

- SSH 포트 20022
- Root 원격 로그인 차단
- sshd의 TCP 20022 LISTEN 상태

### 4.2 UFW 방화벽 설정

인바운드 기본 정책을 차단하고 필요한 TCP 포트만 허용하였다.

```bash
ufw allow 20022/tcp
ufw allow 15034/tcp
ufw default deny incoming
ufw --force enable
ufw status verbose
```

| 포트 | 용도 | 정책 |
|---|---|---|
| 20022/tcp | SSH | 허용 |
| 15034/tcp | Python 앱 | 허용 |
| 기타 인바운드 | 미허용 통신 | 기본 차단 |

Docker에서는 호스트 포트 연결 설정과 컨테이너 내부 방화벽이 함께 통신에 영향을 준다.

## 5. 계정·그룹·권한 구성

### 5.1 계정 및 그룹

| 계정 | 역할 | agent-common | agent-core |
|---|---|---|---|
| agent-admin | 운영 및 cron 실행 | 포함 | 포함 |
| agent-dev | 개발 및 스크립트 관리 | 포함 | 포함 |
| agent-test | QA 및 공유 폴더 테스트 | 포함 | 제외 |

계정별 그룹 소속 확인

```bash
id agent-admin
id agent-dev
id agent-test
```

### 5.2 디렉토리 구성

컨테이너 내부 경로는 다음과 같다.

```text
/home/agent-admin/
└── agent-app/
    ├── agent_app.py
    ├── upload_files/
    ├── api_keys/
    │   └── t_secret.key
    └── bin/
        └── monitor.sh

/var/log/agent-app/
├── monitor.log
└── monitor.lock
```

### 5.3 폴더 권한

| 폴더 | 소유자 | 소유 그룹 | 권한 |
|---|---|---|---|
| upload_files | agent-admin | agent-common | 2770 |
| api_keys | agent-admin | agent-core | 2770 |
| bin | agent-dev | agent-core | 2750 |
| /var/log/agent-app | agent-admin | agent-core | 2770 |

SGID를 적용하여 새 파일과 하위 폴더가 부모 폴더의 소유 그룹을 상속하도록 구성하였다.

권한 확인

```bash
ls -ld /home/agent-admin/agent-app/upload_files
ls -ld /home/agent-admin/agent-app/api_keys
ls -ld /home/agent-admin/agent-app/bin
ls -ld /var/log/agent-app
```

### 5.4 ACL 설정

공유 그룹이 필요한 하위 폴더까지 접근할 수 있도록 상위 디렉토리에 통과 권한을 부여하였다.

```bash
setfacl -m g::---,g:agent-common:--x,o::--- /home/agent-admin
setfacl -m g::---,g:agent-common:--x,o::--- /home/agent-admin/agent-app
```

ACL 확인

```bash
getfacl /home/agent-admin /home/agent-admin/agent-app
```

| 권한 | 의미 |
|---|---|
| r | 읽기 |
| w | 쓰기 |
| x | 파일 실행 또는 폴더 통과 |
| s | SGID가 설정된 그룹 통과 권한 |

상위 폴더의 통과 권한을 부여하고, API 키와 로그 폴더의 접근 권한은 agent-core로 제한하였다.

## 6. 애플리케이션 실행

### 6.1 환경 변수

환경 변수는 로그인 셸에서 불러올 수 있도록 다음 파일에 저장하였다.

```text
/etc/profile.d/agent-app.sh
```

| 환경 변수 | 값 |
|---|---|
| AGENT_HOME | /home/agent-admin/agent-app |
| AGENT_PORT | 15034 |
| AGENT_UPLOAD_DIR | $AGENT_HOME/upload_files |
| AGENT_KEY_PATH | $AGENT_HOME/api_keys/t_secret.key |
| AGENT_LOG_DIR | /var/log/agent-app |

환경 변수 확인

```bash
su - agent-admin -c 'env | grep "^AGENT_"'
```

### 6.2 API 키 파일

테스트 키 파일은 다음 경로에 생성하였다.

```text
/home/agent-admin/agent-app/api_keys/t_secret.key
```

소유자와 그룹 및 권한 확인

```bash
stat -c '%A %a %U %G %n' /home/agent-admin/agent-app/api_keys/t_secret.key
```

확인 결과

```text
-rw-rw---- 660 agent-admin agent-core
```

### 6.3 Python 앱 실행

앱 파일의 소유자와 권한을 설정하였다.

```bash
chown agent-admin:agent-core /home/agent-admin/agent-app/agent_app.py
chmod 640 /home/agent-admin/agent-app/agent_app.py
```

일반 계정으로 전환한 후 앱을 실행하였다.

```bash
su - agent-admin
```

```bash
whoami
```

```bash
python3 "$AGENT_HOME/agent_app.py"
```

Boot Sequence 확인 결과

```text
[1/5] 환경 변수 확인 [OK]
[2/5] 키 파일 확인 [OK]
[3/5] 디렉토리 준비 [OK]
[4/5] 네트워크 바인딩 [OK]
[5/5] 서비스 시작 [OK]
Agent READY
```

제공 앱의 5단계 출력에도 [OK]가 표시되도록 기존 print_step 함수를 사용하였다.

### 6.4 앱 포트 확인

Mac 터미널에서 실행하였다.

```bash
docker exec -u agent-admin agent-b4-1 ss -ltnp
```

TCP 15034 포트가 LISTEN 상태이며 Python 프로세스가 해당 포트를 사용하는 것을 확인하였다.

## 7. 시스템 관제

### 7.1 monitor.sh

저장소의 `monitor.sh`는 컨테이너 내부에서 다음 위치에 배치하였다.

```text
/home/agent-admin/agent-app/bin/monitor.sh
```

| 항목 | 설정 |
|---|---|
| 소유자 | agent-dev |
| 소유 그룹 | agent-core |
| 권한 | 750 |
| 실행 계정 | agent-admin |

권한 및 문법 확인

```bash
ls -l /home/agent-admin/agent-app/bin/monitor.sh
bash -n /home/agent-admin/agent-app/bin/monitor.sh
```

### 7.2 점검 항목

| 항목 | 점검 방법 |
|---|---|
| 프로세스 | pgrep으로 agent_app.py 확인 |
| 포트 | ss로 TCP 15034 LISTEN 확인 |
| 방화벽 | UFW 활성 상태 확인 |
| CPU | /proc/stat의 두 시점 값 비교 |
| 메모리 | free 사용 |
| 디스크 | df -P / 사용 |

프로세스 또는 포트 확인에 실패하면 종료 코드 1로 종료한다.

방화벽 상태 조회 실패 또는 비활성 상태에서는 경고를 출력하고 나머지 점검을 계속한다.

### 7.3 자원 경고 기준

| 항목 | 경고 기준 |
|---|---|
| CPU | 20% 초과 |
| 메모리 | 10% 초과 |
| 디스크 | 80% 초과 |

임계값을 초과하면 `[WARNING]`을 출력한다.

### 7.4 UFW 조회 권한

agent-admin이 UFW 상태를 조회할 수 있도록 제한된 sudo 규칙을 설정하였다.

설정 파일

```text
/etc/sudoers.d/agent-ufw-status
```

설정 내용

```text
agent-admin ALL=(root) NOPASSWD: /usr/sbin/ufw status
```

설정 확인

```bash
visudo -cf /root/agent-ufw-status
```

조회 권한 검증

```bash
su - agent-admin -c 'sudo -n /usr/sbin/ufw status'
```

이 규칙은 UFW 상태 조회 명령만 허용한다.

### 7.5 수동 실행

```bash
su - agent-admin -c '/home/agent-admin/agent-app/bin/monitor.sh'
```

실행 결과 예시

```text
[2026-12-19 12:56:59] PID:4146 PROCESS:agent_app.py PORT:15034 CPU:0.00% MEM:3.04% DISK_USED:1%
```

### 7.6 로그 기록 및 회전

로그 파일 위치

```text
/var/log/agent-app/monitor.log
```

최근 로그 확인

```bash
tail -n 5 /var/log/agent-app/monitor.log
```

로그 관리 정책

- 현재 로그가 약 10MiB를 초과하기 전에 회전
- 현재 로그를 포함해 최대 10개 로그 파일 유지
- flock으로 동시 기록 충돌 방지

프로세스와 포트 점검에 실패하면 현재 구현은 로그 기록 전에 종료한다.

로그 회전 로직은 구현했으며 실제 최대 용량에 도달하는 회전 시험은 별도로 필요하다.

## 8. cron 자동 실행

### 8.1 cron 서비스 시작

```bash
service cron start
```

### 8.2 crontab 등록

agent-admin의 crontab에 다음 작업을 등록하였다.

```cron
* * * * * /home/agent-admin/agent-app/bin/monitor.sh >/dev/null 2>&1
```

별표 5개는 분, 시, 일, 월, 요일을 의미한다.

모든 항목을 별표로 지정하여 매분 실행되도록 설정하였다.

등록 확인

```bash
crontab -u agent-admin -l
```

### 8.3 자동 실행 확인

```bash
sleep 70 && tail -n 3 /var/log/agent-app/monitor.log
```

약 1분 간격으로 로그가 누적되는 것을 확인하였다.

cron의 표준 출력과 오류 출력은 /dev/null로 전달된다. 정상 점검 결과는 스크립트가 monitor.log에 직접 기록한다.

## 9. 수행 결과

| 항목 | 결과 |
|---|---|
| SSH 포트 변경 | 확인 완료 |
| Root 원격 로그인 차단 설정 | 확인 완료 |
| UFW 활성화 | 확인 완료 |
| 계정·그룹 생성 | 완료 |
| 디렉토리 권한 및 ACL | 설정 확인 완료 |
| 환경 변수 및 API 키 파일 | 확인 완료 |
| Python 앱 실행 | Agent READY 확인 |
| TCP 15034 리슨 | 확인 완료 |
| monitor.sh 실행 | 정상 기록 확인 |
| 로그 회전 | 로직 구현 완료 |
| cron 매분 실행 | 로그 누적 확인 |

컨테이너를 재시작한 경우 SSH, cron 및 Python 앱의 실행 상태를 다시 확인해야 한다.

## 10. 증거 자료

설정 명령어와 실행 결과는 [B4_1_report.md](B4_1_report.md)에 정리하였다.

증거 이미지는 [evidence](evidence/) 폴더에 저장하였다.

## 11. 제출 파일

- [B4_1_report.md](B4_1_report.md) — 요구사항 수행 내역서
- [monitor.sh](monitor.sh) — 관제 자동화 스크립트
- [agent_app.py](agent_app.py) — Python 실습 앱
- [evidence/](evidence/) — 증거 이미지