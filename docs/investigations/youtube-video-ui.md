# YouTube 영상 화면 분석

## 근거와 범위

- 사용자가 제공한 이미지 6장을 화면 배치의 기준으로 사용했습니다. 이미지는 영상 일반 화면, 설정 카드, 설명 시트, 댓글 시트와 펼친 답글, 전체 화면입니다. 정지 이미지에서 보이지 않는 전환·실행 결과는 관찰했다고 주장하지 않습니다.
- 사용자 APK의 패키지는 `com.google.android.youtube`, 버전은 `21.47.483-SECONDARY`, 빌드 번호는 `1561317015`, 최소 API는 29, 대상 API는 37입니다. 이는 SDK `aapt2 dump badging`의 정적 결과입니다.
- APK SHA-256은 `26d703afbffdaa6e93df54ab91bbed97dc5945163acde04b93f90ebd6c92fc4e`입니다. REA CLI 6.9.0의 `inspect-artifact`로 인벤토리를 수집했습니다. 부모 Evidence는 `ev_848fd4dd0761711ab992d2224f671457f7ebed4834137c5544989d5a5baa9c98`, 요약 Evidence는 `ev_26a6859f66a3b58f1a2b61e9d8f3636f43911555c9ee42426151441c8cbd1722`입니다.
- REA는 ZIP의 파일 발생 17,003개를 확인했습니다. 이 결과는 패키지 인벤토리이며 앱의 실행 동작을 입증하지 않습니다. 완전 Evidence와 요약은 각각 `dist/youtube-apk-inventory-evidence.json`, `dist/youtube-apk-inventory-summary.json`에 보관했습니다. APK와 대형 Evidence는 커밋하지 않습니다.
- 현재 세션에는 REA MCP 도구가 없어 설치된 CLI를 사용했습니다. `inspect-android-package`는 `REA_JADX_MCP_JAR`가 설정되지 않아 `capability_unavailable`을 반환했습니다. 클래스 디컴파일·실행 흐름 분석은 수행하지 않았습니다. 등록·설치 환경은 변경하지 않았습니다.
- 현재 CLI 명령 목록과 설치된 guidance 검색에서는 오프라인 이미지의 UI를 자동 분석·재구성하는 전용 작업을 확인하지 못했습니다. 이미지 배치 분석은 직접 시각 관찰이며, APK 리소스 분석은 일반 SDK 도구 결과입니다. 둘을 REA 실행 증거로 잘못 표기하지 않습니다.

## 화면 배치

| 영역 | 이미지에서 관찰한 구성 | Replica 적용 기준 |
|---|---|---|
| 일반 영상면 | 첫 이미지의 영상 사각형은 1248×702 픽셀로 16:9입니다. 상단에 내리기·자동재생·자막·설정, 중앙에 이전·재생·다음, 하단에 시간·현재 챕터·전체 화면이 있습니다. | 영상면은 16:9를 유지합니다. 흰 아이콘, 어두운 투명 스크림, 하단 경계의 빨간 탐색 바를 사용합니다. 컨트롤은 영상면 위에만 놓습니다. |
| 일반 상세 영역 | 영상 바로 아래에 제목, 조회수·게시 시기·태그·더보기, 채널, 가로 액션 버튼, 댓글 미리보기, 추천 영상이 순서대로 있습니다. | 제목은 굵은 16sp 안팎으로 두 줄, 보조 정보는 12~14sp를 기준으로 맞춥니다. 구독자수는 채널명 옆에 보조 색으로 표시합니다. |
| 설정 카드 | 바깥 화면은 어두워지고 하단의 별도 흰 카드 안에 핸들과 설정 행이 나타납니다. 각 행은 왼쪽 아이콘·이름, 오른쪽 현재 값·화살표입니다. | 화질·재생 속도·자막을 첫 단계로 두고 같은 카드에서 상세 선택으로 이동합니다. 현재 값과 실제 지원 범위를 사용합니다. |
| 설명 시트 | 영상은 위에 남고, 영상 아래부터 위 모서리가 둥근 시트가 시작합니다. 핸들·큰 제목·닫기, 채널, 좋아요·조회수·게시일 3열, 설명 영역, 챕터가 보입니다. | 플레이어를 가리는 전체 화면 모달 대신 상세 영역의 패널을 사용합니다. 시트 본문은 독립적으로 스크롤하고 헤더·닫기는 접근 가능하게 유지합니다. |
| 댓글 시트 | 상단 영상은 유지됩니다. 핸들, 댓글 제목·정보·닫기, 인기순·최신순 필터, 목록, 아래 입력 줄이 있습니다. | 정렬을 바꾸면 목록을 새로 불러옵니다. 댓글 영역만 스크롤하고 바닥 입력 줄을 유지합니다. 지원되는 쓰기 API가 없으면 동작하는 입력처럼 만들지 않습니다. |
| 답글 | 부모 댓글의 프사 왼쪽에서 내려오는 가는 선과 둥근 갈래가 답글의 프사로 이어집니다. 답글은 가로로 더 들여씁니다. | 사용자 지시대로 새 화면을 열지 않고 같은 댓글 아래에 답글을 펼칩니다. 접기·추가 로딩·실패 재시도를 부모별 상태로 관리합니다. |
| 전체 화면 | 상세 영역이 사라지고 검정 레터박스 안에 영상과 컨트롤이 남습니다. 상단 자동재생·자막·설정, 중앙 재생, 하단 시간·전체 화면 해제·탐색 바가 있습니다. | 일반 화면과 같은 재생 세션·표면을 재사용합니다. 재생 위치·화질·자막을 초기화하지 않습니다. |

이미지의 실제 Android 밀도는 확인하지 못했습니다. 1248픽셀을 임의로 특정 dp 폭으로 간주하지 않습니다. 픽셀 위치는 상대 배치의 근거로 사용하고 dp는 아래의 APK 기본 리소스와 앱 화면 크기에 맞춰 정합니다.

## APK 리소스에서 확인한 수치

SDK `aapt2 dump resources`로 확인한 기본 리소스입니다. 해당 이름이 있다고 모든 화면과 실험 설정에서 이 값이 사용된다는 뜻은 아닙니다. 출력은 `dist/youtube-apk-resources.txt`, 선택값은 `dist/youtube-ui-resource-selection.txt`와 `dist/youtube-video-dimensions.txt`에 있습니다.

| 리소스 | 기본 값 |
|---|---:|
| `bottom_sheet_default_max_width` | 400dp |
| `bottom_sheet_margins` | 8dp |
| `bottom_sheet_padding`·위·아래 | 8dp |
| `bottom_sheet_handle_margin` | 8dp |
| `bottom_sheet_list_icon_size` | 24dp |
| `bottom_sheet_list_item_height` | 48dp |
| `bottom_sheet_list_item_text_margin` | 12dp |
| `bottom_sheet_rounded_corners` | `yt_sys_measurement_radius_cozy` → 12dp |
| `engagement_panel_header_height` | 62dp |
| `engagement_panel_footer_height` | 52dp |
| `engagement_panel_filter_chip_bar_height` | 48dp |
| `comment_text_size` | 14sp |
| `comment_layout_margin_left`·오른쪽 | 16dp |
| `comment_layout_margin_top` | 8dp |
| `comment_layout_padding_top` | 16dp |
| `comment_avatar_size` | 40dp |
| `comment_avatar_size_compact` | 24dp |
| `comment_avatar_margin_right` | 16dp |
| `slim_metadata_subscriber_count_size` | 12sp |
| `fullscreen_button_width`·높이 | 60dp |
| `player_header_option_button_padding` | 12dp |

`comment_replies`의 XML은 수직 `LinearLayout` 안에 별도 수직 목록 컨테이너와 클릭 가능한 14sp 추가 답글 텍스트를 선언합니다. `comment_thread`는 부모 콘텐츠 컨테이너와 하단 구분선을 선언합니다. 이는 같은 계층에 답글을 붙일 수 있는 정적 구조를 보여주지만 실제 화면 전환 동작까지 입증하지 않습니다. 디코딩 결과는 `dist/youtube-comment-replies-tree.txt`, `dist/youtube-comment-thread-tree.txt`에 있습니다.

`slim_video_description`은 설명 텍스트의 좌우 16dp, 상단 16dp, 줄 간격 1.35, `hyperlinksClickable=true`를 선언합니다. 출력은 `dist/youtube-description-tree.txt`에 있습니다. 타임코드가 네이티브에서 어떻게 해석되는지는 디컴파일하지 못했으며, Replica에서는 사용자 요구에 따라 직접 시간 링크를 처리합니다.

## 구현 동작 기준

1. 상단 내리기 버튼은 사용자가 요구한 PiP 진입으로 연결합니다. 이미지의 아래 화살표만으로 실제 YouTube가 OS PiP를 실행한다고 단정하지 않습니다.
2. 자동재생은 토글 상태를 표시하고 영상 종료 이벤트에서만 다음 추천 영상을 엽니다. 시트나 화면 회전으로 종료를 오인하지 않도록 현재 세션을 확인합니다.
3. 자막 버튼은 현재 선택 언어의 on/off를 전환합니다. 설정의 자막 상세 화면에서는 끄기와 실제 제공된 언어 목록을 선택합니다.
4. 화질 목록은 실제 플레이어가 제공하는 소스에서 만듭니다. 2160p가 없는 영상에 가짜 4K 행을 만들지 않습니다. `자동`과 현재 재생 화질을 구분합니다.
5. 설명과 댓글의 `mm:ss`, `h:mm:ss`는 문장 안에서 눌러 이동할 수 있게 합니다. 초와 시 포함 분은 0~59 범위를 확인하고 음수·일반 숫자·단어 일부를 링크로 만들지 않습니다. 이동은 같은 영상 세션에서 재생 위치만 바꿉니다.
6. 챕터는 실제 제공된 챕터 또는 설명의 시간 목록에서 구성합니다. 현재 재생 위치에 해당하는 챕터를 하단 시간 옆에 표시하고 누르면 목록을 엽니다.
7. 댓글 답글은 부모 ID별로 펼침·로딩·다음 페이지·오류 상태를 둡니다. 동일한 답글을 중복 추가하지 않고 원래 댓글 스크롤 위치를 유지합니다.
8. 위로 스와이프는 전체 화면 진입, 전체 화면 아래로 스와이프는 해제로 연결합니다. 좌우 스와이프의 음악·영상 전환과 충돌하지 않게 축을 구분합니다. 탐색 바 드래그를 전체 화면 제스처로 처리하지 않습니다.
9. 전체 화면에서도 PiP·자동재생·자막·설정과 시간·챕터·탐색 바를 유지합니다. 이미지에 보이는 전체 화면의 하단 좋아요·공유·저장은 추가 기능이며 사용자가 지정한 필수 컨트롤이 먼저입니다.

## 남은 검증

- YouTube APK를 실행하지 않았으므로 시트 애니메이션 시간, 드래그 임계값, 서버 실험에 따른 배치, 로그인 상태별 동작은 알 수 없습니다.
- APK 리소스는 플레이어가 실제 지원하는 코덱·4K 디코더·자막 언어·댓글 쓰기 권한을 증명하지 않습니다. Replica의 기능 연결은 고정된 YMusic 소스와 실제 재생 상태를 따릅니다.
- 이미지에는 Cast, 잠금 화면, AI 질문·요약도 보입니다. 사용자 필수 목록에 없는 기능이고 기존 엔진 구현 여부도 별도 확인해야 하므로 이 조사만으로 자동 구현 대상으로 확정하지 않습니다.
