## 1. 개발 환경 설정에 사용한 명령어
- 현재 vscode와 github가 연결되어 있다는 전제 + docker가 설치되어 있다는 전제를 바탕으로 docker와 컨테이너, ubuntu 환경을 확인하고 필요하나 것들을 설치한다.

### 1) docker 
a. uname -m
- uname : unix name. 운영체제 및 시스템 정보 조회용 명령어
- -m : machine. 시스템의 하드웨어 아키텍처 출력하라는 옵션
- 결과 : x86_64
b. docker --version
c. docker ps -a
- docker : docker를 가리켜 제어하는 명령어  
- ps : process status. 실행중이니 컨테이너 목록 조회
- -a : all 
(종료된 컨테이너까지 모두 조회됨. -a 없으면 현재 실행중인 컨테이너만 조회된다)

| 출력 항목 | 의미 |
| CONTAINER ID | 컨테이너 고유 식별 번호 |
| IMAGE	| 컨테이너 생성에 사용된 이미지 |
| COMMAND | 컨테이너 시작 시 실행된 명령어 |
| CREATED | 컨테이너 생성 시점 |
| STATUS | 실행 또는 종료 상태 |
| PORTS	| 연결된 포트 정보 |
| NAMES	| 컨테이너 이름 |

d. docker images
- images : docker에 저장된 이미지 목록 조회

| 출력 항목	| 의미 |
| REPOSITORY | 이미지 이름 |
| TAG | 이미지 버전 등을 구분하는 표시 |ㅎ
| IMAGE ID | 이미지 고유 식별 번호 |
| CREATED | 이미지 생성 시점 |
| SIZE | 이미지 크기 |

* 기타 명령어 : ls -a 
| 구성 요소 | 영문 원형 | 의미 |
| ls | List	| 디렉토리 내부의 파일 및 폴더 목록 조회 |
| -l | Long format | 소유자, 권한, 파일 크기 등 상세 정보 출력 |
| -a | All | 숨김 파일까지 모두 출력 |

### 2) ubuntu 
a. 우분투 이미지 다운로드 : docker pull --platform linux/amd64 ubuntu:22.04
- docker : Docker 제어 명령어
- pull : 원격 이미지 저장소에서 이미지를 다운로드
- --platform : 사용할 운영체제 및 CPU 아키텍처 지정
- linux	: Linux 운영체제
- amd64	: x86-64 CPU 아키텍처
- ubuntu : 다운로드할 이미지 이름
- :	&rarr 이미지 이름과 태그를 구분하는 기호
- 22.04	: Ubuntu 이미지의 버전 태그

### 3) 컨테이너 작업
- 컨테이너 생성 명령어 : 
docker run -dit \
  --name agent-b4-1 \
  --platform linux/amd64 \
  --cap-add=NET_ADMIN \
  -p 127.0.0.1:20022:20022 \
  -p 127.0.0.1:15034:15034 \
  ubuntu:22.04 bash

  - docker run : 컨테이너 생성
  - -d : 백그라운드에서 실행
  - -i : 입력 스트림 유지
  - -t : tty. 가상 터미널 할당.
  - --name : 컨테이너 이름 지정
  - agent-b4-1 : 우리가 지정한 컨테이너 이름
  - --platform : 운영체제 및 CPU 아키텍처 지정
  - --cap-add : Capability Add. 특정 시스템 권한 추가
  - NET_ADMIN : Network Administration. 네트워크 관리 권한
  - -p : Publish. 호스트와 컨테이너의 포트 연결
  - 127.0.0.1 : Mac 자신의 로컬 주소
  - ubuntu:22.04 : 컨테이너 생성에 사용할 이미지
  - bash : Bourne Again Shell. 실행할 명령어 해석기
  - \ : 명령어가 다음 줄까지 이어진다는 의미

  - 참고
  docker run : 새로운 컨테이너 생성 및 실행
  docker stop : 기존 컨테이너 중지
  docker start : 중지된 컨테이너 다시 실행
  docker restart : 기존 컨테이너 중지 후 다시 실행
  docker exec	: 실행 중인 컨테이너 내부에서 명령어 실행

- docker의 포트 매핑과 컨테이너 내부의 방화벽 설정은 별개의 작업이므로 포트번호를 지정하는 것은 동일한 의미의 작업이 아님을 기억할 것

- 컨테이너 진입 명령어  : docker exec -it agent-b4-1 bash
- 우분투 패키지 설치 명령어 : apt-get update 
  - apt	: Advanced Package Tool. 패키지 관리 도구
  - apt-get	: 패키지를 검색, 설치, 삭제, 업데이트하는 명령어
  - update : 원격 패키지 저장소의 최신 목록을 가져오는 옵션
- 설치한 패키지 종류
  - openssh-server : SSH 원격 접속 서버	
  - ufw	: 방화벽 관리	
  - python3	: Python 코드 실행	
  - acl	: 세부 파일 및 디렉토리 접근 권한 관리	
  - cron : 지정된 시간에 명령어 자동 실행	
  - iproute2 : 네트워크 및 포트 상태 조회
  - procps : 프로세스 및 시스템 자원 상태 조회
  - sudo : 다른 사용자 또는 관리자 권한으로 명령 실행	S
  - nano : 터미널에서 파일을 수정하는 편집기
  - curl : 서버에 요청을 보내고 응답 확인  

### 4) ssh 설정 및 root 원격 접근 금지
- ssh 포트 정보 확인 명령어 : cat /etc/ssh/sshd_config
- 포트 변경 전 백업 파일 생성 명령어 : cp -p /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
- ssh 포트 변경 : nano 편집기에서 변경
- 변경 전 : #Port 22 -> 변경 후 : Port 20022
- root 원격 로그인 차단  
- 변경 전 #PermitRootLogin prohibit-password -> 
변경 후 : PermitRootLogin no
- ssh 서비스 재시작 명령어 : service ssh restart
- ssh 포트 상태 확인 명령어 : ss -tulnp | grep sshd
  - ss : Socket Statistics. 네트워크 소켓 상태 조회
  - -t : TCP 소켓 조회
  - -u : UDP 소켓 조회
  - -l : Listening. 접속 대기 상태 조회
  - -n : Numeric. 포트를 숫자로 표시
  - -p : Processes. 프로세스 정보 표시
  - \| : Pipe. 앞 명령어의 결과를 뒤 명령어로 전달
  - grep sshd	: SSH 서버 관련 결과만 검색

- 참고로 tcp/udp는 프로토콜의 한 종류로, 연속된 바이트 스트림 단위로 움직이는게 tcp, 패킷 단위로 움직이는게 udp. tcp는 연결 확인 작업, 누락된 데이터가 있다면 재전송&순서맞추기 등의 작업을 진행하므로 상대적 속도가 느린반면 신뢰성이 높다. udp는 연결 과정없이 바로 전송하고 손실이나 순서를 고려하지 않는다.

### 5) ufw(방화벽) 설정
- 방화벽 상태 확인 명령어 : ufw status verbose
  - ufw	: Uncomplicated Firewall. 방화벽 관리 도구
  - status : 현재 방화벽 상태 조회
  - verbose	: 상세 정보까지 출력
- 방화벽 인바우드 차단 : ufw default deny incoming
- 방화벽 아웃바운드 허용 : ufw default allow outgoing
- 인바운드 허용 포트 설정 : ufw allow 20022/tcp
                      ufw allow 15034/tc
- 방화벽 홠헝화 : ufw enable
- 방화벽에 허용된 규칙 번호 확인 : ufw status numbered (방화벽 규칙에 번호를 붙여서 출력)

### 6) 계정 및 그룹 생성
- 생성해야 할 2개 그룹 존재 여부 확인 명령어
  - getent passwd agent-admin agent-dev agent-test
  - getent group agent-common agent-core
- 그룹 생성 명령어 : groupadd agent-common(agent-core)
- 생성된 그룹 확인 명령어 : getent group agent-common agent-core
  - 해당 명령어로 생성하면 각 그룹의 GID(그룹 id) 확인된다.

- 계정 3개 생성 명령어
  - useradd -m -s /bin/bash agent-test
  - useradd -m -s /bin/bash agent-admin
  - useradd -m -s /bin/bash agent-dev
- 3개 계정 그룹 소속 정하기
  - usermod -aG agent-common,agent-core agent-admin
  - usermod -aG agent-common,agent-core agent-dev
  - usermod -aG agent-common agent-test     

    - user : 사용자
    - add	: 추가
    - useradd	: 새로운 사용자 계정 생성
    - -m : Create Home. 사용자 홈 디렉토리 생성
    - -s : Shell. 사용자의 기본 로그인 셸 지정
    - /bin/bash	Bash : 셸의 실행 경로
    - agent-admin 등	생성할 사용자 계정명

### 7) 디렉토리 생성 및 권한 설계
- 앱 기본 디렉토리 생성 : mkdir -p /home/agent-admin/agent-app
- 업로드 디렉토리 생성 : mkdir -p /home/agent-admin/agent-app/upload_files
- api 키 저장 디렉토리 생성 : mkdir -p /home/agent-admin/agent-app/api_keys
- monitor.sh 스크립트 디렉토리 생성 : mkdir -p /home/agent-admin/agent-app/bin
- 로그 저장용 디렉토리 생성 : mkdir -p /var/log/agent-app

- 기본 디렉토리 소유자 및 그룹 설정 : chown agent-admin:agent-common /home/agent-admin/agent-app
  - 소유자: agent-admin
  - 소유 그룹: agent-common
  - 변경 목적: 운영 계정이 관리하고 협업 그룹이 접근할 수 있도록 구성
- 업로드 디렉토리 소유자 및 그룹 설정 : chown agent-admin:agent-common /home/agent-admin/agent-app/upload_files
  - 소유자: agent-admin
  - 소유 그룹: agent-common
  - 변경 목적: admin, dev, test가 공동으로 사용
- 보안키 디렉토리 소유자 및 그룹 설정 : chown agent-admin:agent-core /home/agent-admin/agent-app/api_keys
  - 소유자: agent-admin
  - 소유 그룹: agent-core
  - 변경 목적: admin과 dev만 사용할 수 있도록 구성
- monior.sh 소유자 및 그룹 설정 : chown agent-dev:agent-core /home/agent-admin/agent-app/bin
  - 소유자: agent-dev
  - 소유 그룹: agent-core
  - 변경 목적: dev가 monitor.sh를 작성하고 admin이 실행하도록 구성
- 로그용 디렉토리 소유자 및 그룹 설정 : chown agent-admin:agent-core /var/log/agent-app
  - 소유자: agent-admin
  - 소유 그룹: agent-core
  - 변경 목적: admin과 dev만 로그에 접근하도록 구성

  <참고 : 디렉토리 구성도>
  /
├── home/
│   ├── agent-admin/
│   │   └── agent-app/
│   │       ├── upload_files/
│   │       ├── api_keys/
│   │       └── bin/
│   ├── agent-dev/
│   └── agent-test/
│
├── etc/
│
└── var/
    └── log/
        └── agent-app/

사용자 홈 디렉토리
디렉토리	소유자	소유 그룹
/	root	root
/home	root	root
/home/agent-admin	agent-admin	agent-admin
/home/agent-dev	agent-dev	agent-dev
/home/agent-test	agent-test	agent-test

애플리케이션 관련 디렉토리
디렉토리	소유자	소유 그룹
agent-app	agent-admin	agent-common
├─ upload_files	agent-admin	agent-common
├─ api_keys	agent-admin	agent-core
└─ bin	agent-dev	agent-core

로그 관련 디렉토리
디렉토리	소유자	소유 그룹
/var	root	root
/var/log	root	root
/var/log/agent-app	agent-admin	agent-core

### 8) acl 설정
- acl : Access Control List 
- chmod로 기본 소유자 및 그룹을 사용자로 등록한 것 외에 특정 사용자나 그룹에게 권한을 별도로 부여할 때 사용
- 예시 명령어 : setfacl -d -m u::rwx,g::rwx,g:agent-common:rwx,m::rwx,o::--- /home/agent-admin/agent-app/upload_files
  - setfacl	: Set File Access Control List
  - -d : Default. 기본 상속 ACL 설정
  - -m : Modify. ACL 수정
  - u::rwx : User. 소유자 권한
  - g::rwx : Group. 소유 그룹 권한
  - g:agent-common:rwx : agent-common 그룹의 권한
  - m::rwx : Mask. 그룹 및 추가 ACL의 최대 유효 권한
  - o::--- : Other. 기타 사용자 권한 제거
  - ,	: 각각의 ACL 설정 항목 구분

  ### 9) 환경변수 설정
  - agent로 시작하는 항목 조회 명령어 : env | grep '^AGENT_'
  - env : Environment. 현재 환경 변수 출력
  - \| : Pipe. 앞 명령어의 결과를 뒤 명령어로 전달
  - grep : 특정 패턴에 해당하는 문자열 검색
  - ^	: 문자열의 시작 위치
  - AGENT_ : 검색할 문자열

- 환경변수 설정 명령어
  - export AGENT_HOME=/home/agent-admin/agent-app
  - export AGENT_PORT=15034
  - export AGENT_UPLOAD_DIR="$AGENT_HOME/upload_files"
  - export AGENT_KEY_PATH="$AGENT_HOME/api_keys/t_secret.key"
  - export AGENT_LOG_DIR=/var/log/agent-app

 ### 10) 보안키 생성
 - 생성 명령어 : printf '%s\n' 'agent_api_key_test' > "$AGENT_KEY_PATH"
 printf	Print Formatted. 지정된 형식으로 문자열 출력
%s	String. 문자열 출력 형식
\n	Newline. 줄바꿈
agent_api_key_test	과제에서 사용할 테스트용 키 값
>	출력 내용을 파일에 저장. 기존 파일이 있다면 덮어씀
$AGENT_KEY_PATH	앞서 설정한 키 파일의 전체 경로 





