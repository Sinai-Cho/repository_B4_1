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