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




