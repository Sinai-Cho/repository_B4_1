# B4-1 서버 보안 및 앱 관제 명령어 정리

이 문서는 macOS의 Docker와 Ubuntu 22.04 컨테이너에서 수행한 실습을 정리한다. 명령마다 실행 위치와 계정을 구분한다.

## 1. 컨테이너 접속 및 도구 설치

### Mac 터미널

~~~bash
docker exec -it agent-b4-1 bash
~~~

- docker exec는 실행 중인 컨테이너에서 명령을 실행한다.
- -i는 표준 입력을 유지하고 -t는 터미널을 할당한다.
- agent-b4-1은 컨테이너 이름이다. bash는 컨테이너 안에서 Bash를 연다.
- 이 실습에서는 기본 사용자 root로 접속했다.

### Ubuntu 컨테이너 · root

~~~bash
apt-get update
apt-get install -y openssh-server ufw acl cron iproute2 procps python3 logrotate sudo
~~~

update는 패키지 목록을 갱신한다. install은 패키지를 설치하며 -y는 설치 확인에 자동으로 동의한다.

| 프로그램 | 역할 | 실습 용도 |
|---|---|---|
| openssh-server | SSH 서버 | 20022 포트 및 Root 원격 로그인 차단 |
| ufw | 방화벽 관리 | 20022/tcp, 15034/tcp 허용 |
| acl | 상세 접근 권한 관리 | getfacl, setfacl |
| cron | 예약 작업 실행 | monitor.sh 매분 실행 |
| iproute2 | 네트워크 상태 도구 | ss로 포트 조회 |
| procps | 프로세스·자원 조회 도구 | ps, pgrep, top, free |
| python3 | Python 실행기 | agent_app.py 실행 |
| logrotate | 로그 회전 도구 | 설치했지만 이번에는 Bash에 회전 로직을 구현 |
| sudo | 명령별 권한 위임 | agent-admin의 UFW 상태 조회 |

## 2. SSH 보안 설정

Ubuntu 컨테이너의 root 계정에서 설정 파일을 작성했다.

~~~bash
printf 'Port 20022\nPermitRootLogin no\n' > /etc/ssh/sshd_config.d/00-agent-hardening.conf
~~~

SSH 서버가 사용할 포트와 Root 원격 로그인 정책을 추가 설정 파일에 저장한다. >는 파일 내용을 새로 쓴다.

~~~bash
mkdir -p -m 0755 /run/sshd
/usr/sbin/sshd -t
~~~

- mkdir의 -p는 필요한 상위 폴더를 만들고, -m 0755는 새 디렉토리의 권한을 지정한다.
- Missing privilege separation directory 오류는 /run/sshd가 없다는 의미다.
- sshd -t는 설정 문법과 호스트 키를 검사한다. 성공하면 보통 출력이 없다.

~~~bash
/usr/sbin/sshd -T | grep -E '^(port|permitrootlogin) '
service ssh start
ss -tulnp | grep sshd
~~~

- sshd -T는 유효 설정을 출력한다. grep -E는 지정한 정규식에 맞는 줄을 고른다.
- service ssh start는 SSH 서비스를 시작한다.
- ss의 -t는 TCP, -u는 UDP, -l은 대기 소켓, -n은 숫자 표시, -p는 프로세스 표시다.
- 파이프 기호는 앞 명령의 출력을 다음 명령에 전달한다.

## 3. 통신 개념

### TCP와 UDP

| 구분 | TCP | UDP |
|---|---|---|
| 전달 | 순서와 재전송을 관리 | 도착과 순서를 기본적으로 보장하지 않음 |
| 비유 | 배송 여부를 확인하는 택배 | 일부를 놓칠 수 있는 방송 |
| 예시 | SSH, 파일 전송 | 실시간 통화의 일부, DNS 질의의 일부 |

### IPv4와 IPv6

- IPv4는 32비트 주소 체계다. 예를 들어 192.168.0.10처럼 0~255 범위의 숫자 네 개를 점 세 개로 구분한다.
- IPv6는 128비트 주소 체계다. 16진수 숫자와 a~f를 사용하고 콜론으로 구분한다.
- 0.0.0.0:20022가 서버의 대기 주소에 표시되면 모든 로컬 IPv4 주소에서 20022 포트를 기다린다는 뜻이다. 접속 출발지의 허용 범위는 방화벽과 네트워크 설정에 따라 달라진다.

## 4. UFW 방화벽

Ubuntu 컨테이너의 root 계정에서 실행했다.

~~~bash
ufw allow 20022/tcp
ufw allow 15034/tcp
ufw default deny incoming
ufw --force enable
ufw status verbose
~~~

SSH와 앱 포트의 TCP 인바운드 연결을 허용한다. 나머지 인바운드 연결은 기본 차단한다. --force는 활성화 확인 질문을 생략한다.

## 5. 계정과 그룹

Ubuntu 컨테이너의 root 계정에서 그룹을 만들었다.

~~~bash
groupadd agent-common
groupadd agent-core
~~~

| 계정 | 기본 그룹 | 추가 그룹 |
|---|---|---|
| agent-admin | agent-common | agent-core |
| agent-dev | agent-common | agent-core |
| agent-test | agent-common | 없음 |

~~~bash
useradd -m -s /bin/bash -g agent-common -G agent-core agent-admin
useradd -m -s /bin/bash -g agent-common -G agent-core agent-dev
useradd -m -s /bin/bash -g agent-common agent-test
id agent-admin && id agent-dev && id agent-test
~~~

- -m은 홈 디렉토리를 만들고, -s는 로그인 셸을 지정한다.
- -g는 기본 그룹, -G는 추가 그룹을 지정한다.
- id는 사용자 번호와 그룹 소속을 확인한다.

## 6. 디렉토리와 권한

### 6.1 디렉토리 생성

Ubuntu 컨테이너의 root 계정에서 시작한다.

~~~bash
su - agent-admin -c 'mkdir -p /home/agent-admin/agent-app'
su - agent-admin -c 'mkdir -p /home/agent-admin/agent-app/upload_files /home/agent-admin/agent-app/api_keys'
install -d -o agent-admin -g agent-core -m 2770 /var/log/agent-app
install -d -o agent-admin -g agent-common -m 2770 /home/agent-admin/agent-app/upload_files
install -d -o agent-admin -g agent-core -m 2770 /home/agent-admin/agent-app/api_keys
install -d -o agent-dev -g agent-core -m 2750 /home/agent-admin/agent-app/bin

su -는 해당 계정의 로그인 환경을 불러오고 -c는 지정한 명령을 실행한다.

install은 파일 복사와 권한 설정에 사용하는 도구다. -d는 디렉토리 생성, -o는 소유자, -g는 소유 그룹, -m은 권한을 지정한다. 패키지 설치는 apt-get install로 수행했다.

### 6.2 SGID와 권한 숫자

SGID는 디렉토리 안에서 새로 생성되는 파일과 하위 디렉토리가 부모의 소유 그룹을 상속하도록 한다.

| 2770의 자리 | 의미 |
|---|---|
| 2 | SGID |
| 7 | 소유자 읽기·쓰기·통과 |
| 7 | 그룹 읽기·쓰기·통과 |
| 0 | 기타 사용자 권한 없음 |

가족의 성씨에 비유하면, SGID가 설정된 폴더에서 새로 태어난 파일이 그 폴더의 그룹 성씨를 물려받는 셈이다. 실제 파일 소유자는 파일을 만든 사용자이며, 그룹 상속과 읽기·쓰기 권한은 별도로 결정된다.

### 6.3 ACL 설정과 확인

~~~bash
setfacl -m g::---,g:agent-common:--x,o::--- /home/agent-admin
setfacl -m g::---,g:agent-common:--x,o::--- /home/agent-admin/agent-app
ls -ld /home/agent-admin /home/agent-admin/agent-app /home/agent-admin/agent-app/upload_files /home/agent-admin/agent-app/api_keys /home/agent-admin/agent-app/bin /var/log/agent-app
getfacl -p /home/agent-admin/agent-app/api_keys /home/agent-admin/agent-app/upload_files /var/log/agent-app
getfacl /home/agent-admin /home/agent-admin/agent-app
~~~

- setfacl -m은 ACL을 수정한다. agent-common에 상위 폴더 통과 권한(--x)을 부여한다.
- 디렉토리의 r은 목록 조회, w는 항목 변경, x는 경로 통과에 필요하다.
- ls -ld는 디렉토리 자체의 소유자·그룹·권한을 표시한다.
- 권한 끝의 +는 추가 ACL이 있음을 나타낸다. 그룹 권한 자리에 보이는 s는 SGID와 그룹 실행·통과 권한이 함께 설정됐다는 뜻이다.
- getfacl -p는 절대 경로를 유지해 상세 ACL을 표시한다.

| 기능 | 역할 |
|---|---|
| SGID | 새 항목에 부모 그룹 상속 |
| chmod | 기본 접근 권한 변경 |
| ACL | 특정 사용자·그룹의 접근 권한 추가 지정 |

## 7. 키 파일과 환경 변수

Ubuntu 컨테이너의 root 계정에서 운영 계정으로 파일을 생성했다.

~~~bash
su - agent-admin -c 'umask 0007; printf "agent_api_key_test\n" > /home/agent-admin/agent-app/api_keys/t_secret.key'
stat -c '%A %a %U %G %n' /home/agent-admin/agent-app/api_keys/t_secret.key
~~~

umask는 새 파일에서 제거할 권한을 지정한다. 0007은 기타 사용자에게 주어질 권한을 제거한다. 일반 파일의 생성 모드가 666이면 결과는 660이다. %A는 문자 권한, %a는 숫자 권한, %U와 %G는 소유자와 그룹, %n은 파일명을 표시한다.

환경 변수는 /etc/profile.d/agent-app.sh에 저장했다.

~~~bash
export AGENT_HOME=/home/agent-admin/agent-app
export AGENT_PORT=15034
export AGENT_UPLOAD_DIR="$AGENT_HOME/upload_files"
export AGENT_KEY_PATH="$AGENT_HOME/api_keys/t_secret.key"
export AGENT_LOG_DIR=/var/log/agent-app
~~~

위 내용은 설정 파일의 내용이다. 운영 계정에서 적용 여부를 확인했다.

~~~bash
su - agent-admin -c 'env | grep "^AGENT_"'
~~~

로그인 셸의 환경 설정은 cron에서 자동으로 불러오지 않는다. 이번 monitor.sh는 고정 로그 경로와 PATH를 자체 설정한다.

## 8. Python 앱 실행

Ubuntu 컨테이너의 root 계정에서 파일 소유권과 권한을 설정했다.

~~~bash
chown agent-admin:agent-core /home/agent-admin/agent-app/agent_app.py
chmod 640 /home/agent-admin/agent-app/agent_app.py
ls -l /home/agent-admin/agent-app/agent_app.py
~~~

소유자는 읽기·쓰기, 그룹은 읽기가 가능하다. Python 인터프리터로 실행할 때 파일 실행 비트는 필요하지 않다.

~~~bash
su - agent-admin
whoami
python3 "$AGENT_HOME/agent_app.py"
~~~

agent-admin 계정인지 확인한 후 앱을 실행한다. Boot Sequence 5단계의 OK와 Agent READY를 확인한다. 앱은 포트에서 대기하므로 종료할 때는 Ctrl+C를 누른다.

Mac의 다른 터미널에서 포트를 확인했다.

~~~bash
docker exec -u agent-admin agent-b4-1 ss -ltnp
~~~

- -u agent-admin은 컨테이너에서 운영 계정으로 명령을 실행한다.
- ss -ltnp는 TCP 대기 포트와 프로세스 정보를 표시한다.
- 15034와 python3가 함께 표시되는지 확인한다.

## 9. 관제 스크립트

Mac에서 개발 계정으로 컨테이너에 접속했다.

~~~bash
docker exec -it -u agent-dev agent-b4-1 bash
~~~

스크립트는 컨테이너 내부의 /home/agent-admin/agent-app/bin/monitor.sh에 작성했다. 저장소에서는 루트의 monitor.sh가 제출본이다.

~~~bash
chmod 750 /home/agent-admin/agent-app/bin/monitor.sh
ls -l /home/agent-admin/agent-app/bin/monitor.sh
bash -n /home/agent-admin/agent-app/bin/monitor.sh
~~~

- 750은 소유자 읽기·쓰기·실행, 그룹 읽기·실행, 기타 사용자 권한 없음을 뜻한다.
- bash -n은 스크립트를 실행하지 않고 문법을 검사한다.
- cat 파일경로 <<'EOF' 방식은 마지막 EOF까지 입력한 내용을 파일로 저장한다. >는 기존 내용을 덮어쓰므로 파일 경로를 확인한다.

관제 항목은 앱 프로세스, TCP 15034, UFW 상태, CPU·메모리·루트 디스크 사용률이다. 프로세스나 포트가 비정상이면 종료 코드 1로 끝난다.

| 항목 | 경고 기준 |
|---|---|
| CPU | 20% 초과 |
| 메모리 | 10% 초과 |
| 디스크 | 80% 초과 |
| UFW | 비활성 또는 조회 실패 |

- pgrep : 실행 중인 프로세스를 검색하여 해당 프로세스의 PID(Process ID)를 반환하는 명령어. ps로도 프로세스 조회 가능하지만 pgrep 를 사용하면 조건에 맞는 프로그램의 pid를 직접 반환한다.
- ss : 네트워크 소켓 상태를 확인하는 명령어.(포트확인용)
- sudo : 방화벽 확인용. 관리자 권한으로 명령어를 실행하는 명령어로, root 계정에만 있는 ufw 확인 권한을 한시적으로 비번없이 admin 계정이 확인할 수 있도록 처리.
- proc/stat : cpu 사용량 검출용. 
- free : 메모리 사용현황 조회하는 명령어
- df : disk free. 파일시스템의 전체 용량, 사용량,, 남은 용량 등을 조회하는 명령어. 

## 10. UFW 조회 권한 위임

Ubuntu 컨테이너의 root 계정에서 제한된 sudo 규칙을 준비하고 검사한 후 적용했다.

~~~bash
printf '%s\n' 'agent-admin ALL=(root) NOPASSWD: /usr/sbin/ufw status' > /root/agent-ufw-status
visudo -cf /root/agent-ufw-status
~~~

문법 검사에서 parsed OK를 확인한 다음 적용한다.

~~~bash
install -o root -g root -m 0440 /root/agent-ufw-status /etc/sudoers.d/agent-ufw-status
su - agent-admin -c 'sudo -n /usr/sbin/ufw status'
~~~

0440은 소유자와 그룹에 읽기 권한만 부여한다. NOPASSWD는 지정된 명령의 비밀번호 입력을 생략한다. sudo -n은 비밀번호를 묻지 않고 실행한다.

| 구분 | ACL | sudo 권한 |
|---|---|---|
| 대상 | 파일·폴더 | 명령 실행 |
| 예시 | 상위 폴더 통과 | ufw status 실행 |
| 방식 | 해당 사용자의 접근 권한 적용 | 허용한 명령만 root로 실행 |

## 11. 수동 관제와 로그

Ubuntu 컨테이너에서 root가 운영 계정으로 실행했다.

~~~bash
su - agent-admin -c '/home/agent-admin/agent-app/bin/monitor.sh'
~~~

실행 결과 예시

~~~text
[2026-12-19 12:56:59] PID:4146 PROCESS:agent_app.py PORT:15034 CPU:0.00% MEM:3.04% DISK_USED:1%
~~~

수치는 실행 시점에 따라 달라진다. 성공한 점검은 /var/log/agent-app/monitor.log에 기록한다. 현재 스크립트는 로그 크기가 10MiB를 넘기기 전에 회전하고 현재 파일을 포함해 최대 10개를 유지한다. flock으로 동시 기록 충돌을 줄인다. 실제 최대 크기 도달에 따른 회전 시험은 별도 확인이 필요하다.

## 12. cron 매분 실행

Ubuntu 컨테이너의 root 계정에서 cron 서비스를 시작하고 기존 예약을 확인했다.

~~~bash
service cron start
crontab -u agent-admin -l
~~~

crontab -u는 대상 계정을 지정하고 -l은 등록 내용을 조회한다.

기존 예약이 없는 실습 계정에 다음 명령으로 등록했다. 이 방식은 기존 crontab을 교체하므로 기존 작업이 있다면 먼저 보존해야 한다.

~~~bash
printf '%s\n' '* * * * * /home/agent-admin/agent-app/bin/monitor.sh >/dev/null 2>&1' | crontab -u agent-admin -
crontab -u agent-admin -l
~~~

| 별표 순서 | 시간 단위 |
|---|---|
| 1 | 분 |
| 2 | 시 |
| 3 | 일 |
| 4 | 월 |
| 5 | 요일 |

별표 다섯 개는 매분 실행을 뜻한다. 표준 출력과 오류 출력은 /dev/null로 보낸다. 스크립트가 성공 기록을 monitor.log에 직접 쓴다. cron 실행 중 콘솔 경고와 오류는 이 설정에서 폐기된다.

~~~bash
sleep 70 && tail -n 3 /var/log/agent-app/monitor.log
~~~

sleep은 70초 대기한다. &&는 앞 명령이 성공하면 다음 명령을 실행한다. tail -n 3은 최근 3줄을 표시한다. 약 1분 간격으로 기록이 늘어나는지 확인한다.

