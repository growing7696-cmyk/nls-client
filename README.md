# NLS Client

macOS용 **비공식** Roblox 실행기입니다. 모드, 스카이박스, FastFlags, Roblox 설정을 한곳에서 관리합니다.
[Fishstrap](https://github.com/fishstrap/fishstrap)과 Bloxstrap을 바탕으로 SwiftUI로 새로 만들었으며, 두 팀과 Roblox와는 관련이 없습니다.

> [!WARNING]
> 베타입니다. Roblox 앱 안의 파일을 바꾸는 프로그램이며, 사용에 따른 책임은 본인에게 있습니다.

*An unofficial native macOS launcher for Roblox, based on Fishstrap. The app is currently in Korean only.*

## 설치

1. [최신 버전](https://github.com/growing7696-cmyk/nls-client/releases/latest)에서 `NLS-Client.zip`을 받아 압축을 풉니다. (macOS 13 이상)
2. `NLS Client.app`을 응용 프로그램 폴더로 옮깁니다.
3. 처음 열면 Apple 공증이 없는 앱이라 macOS가 막습니다. 시스템 설정 > 개인정보 보호 및 보안에서 **그래도 열기**를 누르세요.

모드 적용이 막히면 같은 화면의 앱 관리에서 이 앱을 허용하세요. 자동 업데이트는 없습니다.

공증 없는 앱을 열기 꺼려지면 직접 빌드하세요.

```bash
xcode-select --install   # 명령줄 도구가 없을 때만
git clone https://github.com/growing7696-cmyk/nls-client
cd nls-client
./build.sh
open dist
```

## 기능

- **모드:** 예전 커서, 효과음, 아바타 배경, 사용자 글꼴, 직접 넣은 파일. 원본은 백업하고, 끄면 되돌립니다.
- **FastFlags:** 편집기, JSON 가져오기, 프리셋. Roblox가 허용한 플래그만 실제로 적용됩니다.
- **Roblox 설정:** 최대 프레임, 그래픽 품질, 마우스 감도 등
- **서버:** 최근 서버, 다시 참가, 초대 링크, 서버 위치(기본 꺼짐, 서버 IP를 rovalra.com으로 보냅니다)
- **기타:** 로그와 캐시 정리, 웹사이트 플레이 버튼 연결(기본 꺼짐)

Discord 상태 표시, 채널 변경, Roblox Studio, 지역별 서버 찾기, 실행 화면 테마, 이모지 모드는 없습니다.

## 스카이박스

**사진으로 만들기:** 모드 화면에서 사진을 고르거나 끌어다 놓으면 하늘이 됩니다. 이전 하늘은 휴지통으로 갑니다.
새 기능이라 실제 게임 안에서 보이는 모습은 아직 확인하지 못했습니다.

**직접 넣기:** 모드 폴더의 `PlatformContent/pc/textures/sky`에 `sky512_ft`, `bk`, `lf`, `rt`, `up`, `dn` `.tex` 파일(DDS)을 넣으세요.
가상본이 아니라 **복사**해야 합니다. 자체 하늘을 쓰는 게임에서는 보이지 않습니다.

"RIVALS 하늘에도 적용"은 기본으로 꺼져 있습니다. Roblox의 에셋 캐시를 수정하는 기능이라 **계정이 제재될 수 있고**,
Roblox나 게임이 업데이트되면 언제든 안 될 수 있습니다. RIVALS에 한 번 접속해 하늘을 받은 뒤부터 적용됩니다.

## 데이터 폴더

`~/Library/Application Support/Fishstrap`을 씁니다. Fishstrap in Mac과 일부러 같은 폴더를 쓰므로 모드와 FastFlags가 이어집니다.
폴더가 다르면 이미 바뀐 Roblox 파일을 원본으로 잘못 백업할 수 있습니다.

## 되돌리기

모드와 FastFlags를 모두 끄고 이 앱으로 Roblox를 한 번 실행하면 원본으로 돌아갑니다. 그다음 앱과
`~/Library/Application Support/Fishstrap` 폴더를 지우세요. Roblox를 다시 설치해도 됩니다.

## 라이선스

MIT. 모드 파일과 여러 동작 규칙은 [Fishstrap](licenses/LICENSE.Fishstrap)과 [Bloxstrap](licenses/LICENSE.Bloxstrap)에서 가져왔습니다.
