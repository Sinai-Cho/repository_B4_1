# B4-1 서버 보안 및 앱 관제 수행 내역서

## 1. 과제 개요

Ubuntu 서버의 보안 설정을 구성하고 Python 애플리케이션의 상태를 자동으로 점검하도록 Bash 기반 관제 스크립트를 구현하였다.

### 실습 환경

| 항목 | 구성 |
|---|---|
| 호스트 OS | macOS |
| 가상 환경 | Docker |
| 컨테이너 | agent-b4-1 |
| Linux 배포판 | Ubuntu 22.04 |
| 앱 실행 언어 | Python |
| 관제 스크립트 | Bash |
| 방화벽 | UFW |
| 자동 실행 | cron |

## 2. 서버 보안 기본 설정

### 2.1 SSH 설정

SSH 접속 포트를 20022로 변경하고 Root 원격 로그인을 차단하였다.

설정 파일

```text
/etc/ssh/sshd_config.d/00-agent-hardening.conf
```

설정 내용

```text
Port 20022
PermitRootLogin no
```

검증 명령어

```bash
/usr/sbin/sshd -t
/usr/sbin/sshd -T | grep -E '^(port|permitrootlogin) '
ss -tulnp | grep sshd
```

확인 결과

```text
port 20022
permitrootlogin no
```

SSH 프로세스가 TCP 20022 포트에서 대기하는 것을 확인하였다.

포트 변경은 기본 포트를 대상으로 하는 자동 접속 시도를 줄이는 데 도움이 된다. Root 원격 로그인 차단은 관리자 계정에 대한 직접적인 원격 로그인을 제한한다.

증거 자료

- [ ] SSH 설정값 확인 화면
![SSH 설정 확인](evidence/02_1_ssh설정_roor계정설정.png)
- [ ] SSH 20022 포트 리슨 화면
![SSH 설정 확인](evidence/02_2_ssh실행및설정확인.png)

### 2.2 UFW 방화벽 설정

인바운드 기본 정책을 차단으로 설정하고 필요한 TCP 포트 2개를 허용하였다.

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

확인 결과

```text
Status: active
Default: deny (incoming), allow (outgoing), deny (routed)
```

IPv4 및 IPv6 허용 규칙을 확인하였다.

Docker의 호스트 포트 연결은 Mac의 127.0.0.1로 제한하였다. 실제 통신 경로에는 Docker의 네트워크 설정도 영향을 준다.

증거 자료

- [ ] UFW 활성화 및 허용 규칙 화면
![ufw 설정 확인](evidence/03_ufw설정및활성화.png)

## 3. 계정·그룹·디렉토리 권한 구성

### 3.1 계정 및 그룹

역할별로 계정을 구분하고 필요한 그룹에 소속시켰다.

| 계정 | 역할 | agent-common | agent-core |
|---|---|---|---|
| agent-admin | 운영 및 cron 실행 | 포함 | 포함 |
| agent-dev | 개발 및 스크립트 관리 | 포함 | 포함 |
| agent-test | QA 및 공유 폴더 테스트 | 포함 | 제외 |

검증 명령어

```bash
id agent-admin
id agent-dev
id agent-test
```

증거 자료

- [ ] 계정별 그룹 소속 확인 화면
![계정 설정 확인](evidence/04_계정및그룹생성.png)

### 3.2 디렉토리 구조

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

### 3.3 폴더 소유자와 권한

| 경로 | 소유자 | 소유 그룹 | 권한 |
|---|---|---|---|
| upload_files | agent-admin | agent-common | 2770 |
| api_keys | agent-admin | agent-core | 2770 |
| bin | agent-dev | agent-core | 2750 |
| /var/log/agent-app | agent-admin | agent-core | 2770 |

폴더 생성 및 권한 설정 예시

```bash
install -d -o agent-admin -g agent-common -m 2770 /home/agent-admin/agent-app/upload_files
install -d -o agent-admin -g agent-core -m 2770 /home/agent-admin/agent-app/api_keys
install -d -o agent-admin -g agent-core -m 2770 /var/log/agent-app
install -d -o agent-dev -g agent-core -m 2750 /home/agent-admin/agent-app/bin
```

SGID를 설정하여 새 파일과 하위 디렉토리가 부모 디렉토리의 소유 그룹을 상속하도록 구성하였다.

새 파일의 읽기·쓰기 권한은 파일 생성 시 권한과 umask의 영향을 받는다.

### 3.4 ACL 설정

공유 폴더에 접근할 수 있도록 상위 디렉토리에 agent-common 그룹의 통과 권한을 부여하였다.

```bash
setfacl -m g::---,g:agent-common:--x,o::--- /home/agent-admin
setfacl -m g::---,g:agent-common:--x,o::--- /home/agent-admin/agent-app
```

ACL 확인 명령어

```bash
getfacl /home/agent-admin /home/agent-admin/agent-app
```

확인 결과

```text
user::rwx
group::---
group:agent-common:--x
mask::--x
other::---
```

agent-common 그룹은 상위 폴더의 경로를 통과할 수 있다. 하위 폴더에서는 각 폴더의 권한에 따라 접근 여부가 결정된다.

폴더 권한 확인 명령어

```bash
ls -ld /home/agent-admin /home/agent-admin/agent-app /home/agent-admin/agent-app/upload_files /home/agent-admin/agent-app/api_keys /home/agent-admin/agent-app/bin /var/log/agent-app
```

```bash
getfacl -p /home/agent-admin/agent-app/api_keys /home/agent-admin/agent-app/upload_files /var/log/agent-app
```

증거 자료

- [ ] 디렉토리 소유자·그룹·권한 화면
![디렉토리 설정 확인](evidence/05_2_설정확인1.png)
- [ ] ACL 확인 화면
![권한 및 acl 설정](evidence/05_1_디렉토리_권한_acl설정.png)
![acl 확인](evidence/05_3_설정확인2.png)
- [ ] API 키·공유·로그 폴더 권한 화면
![api 키_공유_로그 폴더 권한 확인](evidence/05_3_설정확인2.png)

## 4. 애플리케이션 실행 환경 구성

### 4.1 환경 변수

환경 변수 설정 파일을 작성하였다.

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

환경 변수 확인 명령어

```bash
su - agent-admin -c 'env | grep "^AGENT_"'
```

운영 계정의 로그인 환경에서 환경 변수 5개가 출력되는 것을 확인하였다.

### 4.2 API 키 파일

키 파일은 agent-core 그룹이 접근할 수 있도록 구성하였다.

```text
/home/agent-admin/agent-app/api_keys/t_secret.key
```

파일 생성 명령어

```bash
su - agent-admin -c 'umask 0007; printf "agent_api_key_test\n" > /home/agent-admin/agent-app/api_keys/t_secret.key'
```

권한 확인 결과

```text
-rw-rw---- 660 agent-admin agent-core
```

키 파일의 소유자와 그룹에 읽기·쓰기 권한을 부여하였다.

### 4.3 Python 앱 실행

Python 앱의 소유자와 권한을 설정하였다.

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

실행 결과

```text
[1/5] 환경 변수 확인 [OK]
[2/5] 키 파일 확인 [OK]
[3/5] 디렉토리 준비 [OK]
[4/5] 네트워크 바인딩 [OK]
[5/5] 서비스 시작 [OK]
Agent READY
```

제공된 앱의 5단계 출력에 기존 print_step 함수를 사용하도록 수정하였다.

포트 확인 명령어

```bash
ss -ltnp
```

Python 앱이 0.0.0.0:15034에서 LISTEN 상태인 것을 확인하였다.

증거 자료

- [ ] 환경 변수 적용 화면
![환경변수 확인](evidence/07_환경변수설정.png)
- [ ] 키 파일 소유자·그룹·권한 화면
![키 파일 권한 확인](evidence/06_api_key작성및권한설정.png)
- [ ] agent-admin 계정 확인 화면
![일반 계정 앱 실행 확인](evidence/10_2계정변경및앱실행.png)
- [ ] Boot Sequence 5단계 [OK] 및 Agent READY 화면
![Boot Sequence 출력](evidence/10_1_app실행_수정.png)
- [ ] Python 앱 15034 포트 리슨 화면
![포트 리슨 확인](evidence/10_3_터미널2_네트워크상태조회.png)

## 5. 시스템 관제 자동화

### 5.1 monitor.sh 구현

파일 위치

```text
/home/agent-admin/agent-app/bin/monitor.sh
```

파일 권한

```text
-rwxr-x--- agent-dev agent-core
```

권한 설정 명령어

```bash
chmod 750 /home/agent-admin/agent-app/bin/monitor.sh
```

문법 검사 명령어

```bash
bash -n /home/agent-admin/agent-app/bin/monitor.sh
```

### 5.2 점검 항목

| 항목 | 점검 방식 |
|---|---|
| 프로세스 | pgrep으로 agent_app.py 실행 확인 |
| 포트 | ss로 TCP 15034 LISTEN 확인 |
| 방화벽 | ufw status로 활성 상태 확인 |
| CPU | /proc/stat의 두 시점 값을 비교 |
| 메모리 | free로 사용률 계산 |
| 디스크 | df -P /로 루트 파티션 사용률 조회 |

프로세스 또는 포트가 비정상이면 종료 코드 1로 종료하도록 구현하였다.

방화벽 상태를 조회할 수 없거나 비활성 상태이면 경고를 출력한다.

### 5.3 자원 경고 기준

| 항목 | 경고 조건 |
|---|---|
| CPU | 20% 초과 |
| 메모리 | 10% 초과 |
| 디스크 | 80% 초과 |

임계값을 초과하면 [WARNING]을 출력하도록 구현하였다.

### 5.4 UFW 조회 권한 위임

일반 계정에서 UFW 상태를 조회하기 위해 제한된 sudo 규칙을 구성하였다.

설정 파일

```text
/etc/sudoers.d/agent-ufw-status
```

설정 내용

```text
agent-admin ALL=(root) NOPASSWD: /usr/sbin/ufw status
```

문법 검사 및 적용

```bash
visudo -cf /root/agent-ufw-status
install -o root -g root -m 0440 /root/agent-ufw-status /etc/sudoers.d/agent-ufw-status
```

조회 확인

```bash
su - agent-admin -c 'sudo -n /usr/sbin/ufw status'
```

agent-admin이 비밀번호 없이 UFW 상태를 조회할 수 있음을 확인하였다.

해당 규칙으로 방화벽 변경 권한은 부여하지 않았다.

### 5.5 수동 관제 실행

```bash
su - agent-admin -c '/home/agent-admin/agent-app/bin/monitor.sh'
```

실행 결과

```text
[2026-12-19 12:56:59] PID:4146 PROCESS:agent_app.py PORT:15034 CPU:0.00% MEM:3.04% DISK_USED:1%
```

| 항목 | 결과 |
|---|---|
| 프로세스 | agent_app.py |
| PID | 4146 |
| 포트 | 15034 |
| CPU | 0.00% |
| 메모리 | 3.04% |
| 디스크 | 1% |
| 자원 경고 | 발생하지 않음 |

프로세스와 포트 점검에 성공한 실행 기록에 해당 정보를 포함하도록 구성하였다.

현재 구현에서는 프로세스 또는 포트 점검에 실패하면 로그 기록 전에 종료한다.

### 5.6 로그 기록 및 회전

로그 경로

```text
/var/log/agent-app/monitor.log
```

최근 로그 확인

```bash
tail -n 3 /var/log/agent-app/monitor.log
```

로그 파일이 약 10MiB를 초과하기 전에 회전하도록 Bash 스크립트에 구현하였다.

현재 로그와 백업 로그를 포함해 최대 10개 파일을 유지하도록 구성하였다.

동시 기록 충돌을 줄이기 위해 flock을 사용하였다.

로그 회전 로직은 구현했으며, 실제 10MiB 도달에 따른 회전 동작은 별도 부하 시험이 필요하다.

증거 자료

- [ ] monitor.sh 소유자·그룹·750 권한 화면
![포트 리슨 확인](evidence/11_2_모니터파일권한설정.png)

- [ ] monitor.sh 수동 실행 결과
![포트 리슨 확인](evidence/13_모니터파일최초실행및결과.png)

- [ ] monitor.log 최근 기록 화면 (누적된 기록과 동일한 화면)
![포트 리슨 확인](evidence/14_4_로그누적기록.png)

## 6. cron 자동 실행

### 6.1 cron 서비스 시작

```bash
service cron start
```

### 6.2 매분 실행 등록

agent-admin의 crontab에 다음 작업을 등록하였다.

```text
* * * * * /home/agent-admin/agent-app/bin/monitor.sh >/dev/null 2>&1
```

등록 내용 확인

```bash
crontab -u agent-admin -l
```

별표 5개는 분, 시, 일, 월, 요일을 의미한다.

모든 항목을 별표로 지정하여 매분 실행되도록 설정하였다.

### 6.3 자동 실행 결과

1분 이상 기다린 후 monitor.log에 새 기록이 추가되는 것을 확인하였다.

```text
[2026-12-19 12:46:03] PID:4146 CPU:0.17% MEM:3.11% DISK_USED:1%
[2026-12-19 12:47:02] PID:4146 CPU:0.00% MEM:3.14% DISK_USED:1%
[2026-12-19 12:48:02] PID:4146 CPU:0.17% MEM:3.20% DISK_USED:1%
```

이후 로그 형식을 변경하여 프로세스 이름과 포트 정보도 기록하였다.

```text
[2026-12-19 12:54:02] PID:4146 PROCESS:agent_app.py PORT:15034 CPU:0.00% MEM:3.08% DISK_USED:1%
```

현재 cron의 표준 출력과 오류 출력은 /dev/null로 전달된다. 성공한 점검 결과는 스크립트가 monitor.log에 직접 기록한다.

증거 자료

- [ ] agent-admin crontab 등록 화면
![admin cron 등록 확인](evidence/14_1_cron예약설정및실행누적기록.png)
- [ ] 1분 간격으로 누적된 로그 화면
![로그 누적 확인](evidence/14_4_로그누적기록.png)

## 7. 수행 결과 및 운영 시 참고사항

| 요구사항 | 수행 결과 |
|---|---|
| SSH 포트 변경 | 확인 완료 |
| Root 원격 로그인 차단 설정 | 확인 완료 |
| UFW 활성화 및 포트 제한 | 확인 완료 |
| 계정·그룹 구성 | 생성 완료 |
| 디렉토리 권한 및 ACL | 설정 확인 완료 |
| 환경 변수 및 키 파일 | 확인 완료 |
| 일반 계정 앱 실행 | Agent READY 확인 |
| 프로세스 및 포트 점검 | 정상 실행 확인 |
| 자원 사용률 수집 | 정상 기록 확인 |
| 로그 회전 | 스크립트 구현 완료 |
| cron 매분 실행 | 로그 누적 확인 |

컨테이너를 재시작하면 SSH와 cron 서비스 및 Python 앱의 실행 상태를 다시 확인해야 한다.

Docker 환경에서는 컨테이너 내부 방화벽과 호스트 포트 연결 설정이 함께 통신에 영향을 준다.

## 8. 제출 파일

- B4_1_report.md
- monitor.sh
- agent_app.py

agent_app.py에는 Boot Sequence 5단계의 [OK] 출력을 반영하였다.