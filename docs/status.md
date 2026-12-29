# 개발 상태

## 0.27.30 분할화면 탐색창 기본 330dp 및 크기 입력 설정 추가

- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart), [widget_test.dart](apps/replica/test/widget_test.dart): 분할화면 탐색 패널 기본 너비를 `330dp`로 조정하고, `설정 > 디스플레이`에 `분할화면 탐색창 크기` 숫자 입력 다이얼로그(`260~600dp`, 기본값 복원 버튼 포함, `app_settings.json`의 `split_workspace_width`로 저장)를 추가했다.
- 앱 버전을 `0.27.30+105`로 올렸다.
- `./scripts/check-android.ps1`(포맷 0건 변경, 분석 경고 없음, Flutter 테스트 136건 통과, Release APK 빌드) 통과를 확인했다.
- `v0.27.30` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.30`, 커밋 `565a071`)를 게시했고 `Replica-0.27.30-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`7f723076d9f7aae243afccd5a870ea0dd198546736ca66ad976fb0bfe8325515`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 분할화면 탐색창 크기 입력·반영과 기존 앱 위 업데이트 설치는 미검증이다.

## 0.27.29 영상 정보 제목·추천 검색어·다시보기·분할 350dp·각진 챕터바·종료 시 알림 해제

- [video_description_panel.dart](apps/replica/lib/ui/video_description_panel.dart): 영상 정보 더보기 상단 제목의 `maxLines: 2`와 말줄임(`ellipsis`)을 제거해 전체 제목이 표시되도록 수정했다.
- [InnertubeSupplement.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/InnertubeSupplement.kt), [ReplicaBackend.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ReplicaBackend.kt), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): YouTube 자동완성(`search_suggestions`)을 연결해 검색창 입력 중 추천 검색어 목록(탭 시 바로 검색, 오른쪽 `↖` 버튼으로 검색창 채우기)을 표시하도록 추가했다.
- [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart), [video_watch_session.dart](apps/replica/lib/ui/video_watch_session.dart): 영상이 끝까지 재생되었을 때(`ended && !playing`) 중앙 버튼에 다시보기 아이콘(`Icons.replay_rounded`)을 표시하고 누르면 0초부터 다시 재생하도록 수정했다. 챕터별 재생바 모서리 반지름을 `trackRect.height / 2`에서 `1.0dp`로 줄여 각지게 변경했다.
- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart), [widget_test.dart](apps/replica/test/widget_test.dart): 분할화면 크기조절 핸들을 제거하고 탐색 패널 너비를 `350dp`로 고정했다. 좌우 분할 조건(`_isSplitLayout`)을 `shortestSide >= 600 && width > height && width - 8 >= 720`으로 통일했다.
- [replica_audio_handler.dart](apps/replica/lib/playback/replica_audio_handler.dart), [AndroidManifest.xml](apps/replica/android/app/src/main/AndroidManifest.xml): `ReplicaAudioServiceHandler.onTaskRemoved()`에서 `stop()`을 호출하고 `AudioService`에 `android:stopWithTask="true"`를 추가해 최근 앱에서 스와이프 종료 시 상단 알림 배너도 함께 종료되도록 수정했다.
- 앱 버전을 `0.27.29+104`로 올렸다.
- `./scripts/check-android.ps1`(포맷 0건 변경, 분석 경고 없음, Flutter 테스트 136건 통과, Release APK 빌드) 통과를 확인했다.
- `v0.27.29` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.29`, 커밋 `a90ef42`)를 게시했고 `Replica-0.27.29-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`b049a1d26c48764c816357fe22909e05537e90957969e0b1121f775c52ab7d13`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 추천 검색어 응답, 다시보기 버튼, 챕터 재생바 모양, 분할화면 고정 너비, 앱 종료 시 알림 배너 소거 및 기존 앱 위 업데이트 설치는 미검증이다.

## 0.27.28 미지원 기본 화질의 UI 실제 화질 동기화

- [InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt): `playerState()`의 `quality`를 요청값(`qualityMode`) 그대로 내보내지 않고, 현재 영상이 지원하는 목록 기준으로 해석한 화질(`effectiveReportedQuality`)로 동기화해 전달한다.
- [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart): 화질 설정 시트에서도 요청 화질이 현재 영상의 지원 목록에 없으면 실제 재생 화질(`actualQuality`)을 선택 상태로 동기화해 표시한다.
- 앱 버전을 `0.27.28+103`으로 올렸다.
- `./scripts/check-android.ps1`(포맷 0건 변경, 분석 경고 없음, Flutter 테스트 136건 통과, Release APK 빌드) 통과를 확인했다.
- `v0.27.28` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.28`, 커밋 `4aa4867`)를 게시했고 `Replica-0.27.28-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`444b77053ead0cda7ad09b47ae445f3d71a24ce6083168ac94df8bf942770055`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 저화질 전용 영상의 화질 표시 동기화와 기존 앱 위 업데이트 설치는 미검증이다.

## 0.27.27 탐색 미리보기 오버레이 투명도 90%·채널 초기 로딩 튐 제거

- [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart): 재생바 탐색 미리보기 위 검은색 오버레이를 `Color(0x61000000)`에서 `Color(0x1A000000)`(투명도 90%, 검은색 불투명도 10%)으로 변경했다.
- [channel_page.dart](apps/replica/lib/ui/channel_page.dart), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 채널 주소 조회 중(`_PendingChannelEntry`)과 `ChannelPage` 최초 로딩 중에는 플로팅 뒤로가기 버튼과 중앙 로딩 인디케이터만 표시하고, 채널 정보가 도착한 뒤 완성된 헤더·배너·탭을 제위치에 한 번에 렌더링하도록 수정했다.
- 앱 버전을 `0.27.27+102`로 올렸다.
- `./scripts/check-android.ps1`(포맷 0건 변경, 분석 경고 없음, Flutter 테스트 136건 통과, Release APK 빌드) 통과를 확인했다.
- `v0.27.27` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.27`, 커밋 `9697815`)를 게시했고 `Replica-0.27.27-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`0f6336a3b9ad671e665fcf345ff222a778ebef0db8189d619c77d44d34eb5b1d`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 탐색 미리보기 밝기, 채널 최초 로딩 전환과 기존 앱 위 업데이트 설치는 미검증이다.

## 0.27.26 자동(화질) 제거 및 YMusicV4 `release-v4.0.29` 업데이트

- [VideoQualityPolicy.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/VideoQualityPolicy.kt), [InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart), [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart), [video_watch_layout.dart](apps/replica/lib/ui/video_watch_layout.dart): 화면 크기·회전·PiP 전환 시 수동 화질 전환을 유발하던 `자동 (화질)`(`auto_resolution`) 옵션과 `dpr`·`viewportQualityJob` 로직을 제거했다. 기존 저장값 `auto_resolution`은 로드·적용 시 `auto`로 자동 폴백한다. 네트워크 전환 자동 복구와 Wi-Fi↔모바일 기본 화질 자동 전환은 유지했다.
- `vendor/YMusicV4` 서브모듈 포인터를 `62984b6de`(`release-v4.0.27-4-g62984b6de`)에서 최신 정식 릴리스 `ea69b06b4`(`release-v4.0.29`)로 올렸다(서브모듈 내부 수정 없음). 이에 맞춰 [check-android.ps1](scripts/check-android.ps1)의 프리빌드 네이티브 라이브러리(`.so`) 버전을 `4.0.29`로, [gradle-wrapper.properties](apps/replica/android/gradle/wrapper/gradle-wrapper.properties)를 Gradle `9.8.2`로, [settings.gradle.kts](apps/replica/android/settings.gradle.kts)를 AGP `9.5.3`·Kotlin `2.4.21`로, [build.gradle.kts](apps/replica/android/app/build.gradle.kts)의 `compileSdk`를 `37.1`(`targetSdk = 36` 유지)로 맞췄다.
- [VideoQualityPolicyTest.kt](apps/replica/android/app/src/test/kotlin/io/replicamedia/replica/VideoQualityPolicyTest.kt)를 레거시 `auto_resolution` 폴백 테스트로 갱신했고 앱 버전을 `0.27.26+101`로 올렸다.
- `./scripts/check-android.ps1`(포맷 0건 변경, 분석 경고 없음, Flutter 테스트 136건 통과, Release APK 빌드)과 Android Kotlin 단위 테스트(`VideoQualityPolicyTest`, `FullscreenLandscapeOrientationTest`) 통과를 확인했다.
- `v0.27.26` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.26`, 커밋 `8ea2234`)를 게시했고 `Replica-0.27.26-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`388fd1fadc3aef5c6416e83d9406d51135aa68c0b6ad9c57bc0bdb77690cad53`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 검색·영상/음악 재생, `자동` 폴백 동작, 엔진 JS OTA 교체 및 기존 앱 위 업데이트 설치는 미검증이다.

## 0.27.25 음악 재시작 재개 수정·음악 탭 지연 스크롤·볼륨 스트림 보강

- [YMusicPlayerBridge.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/YMusicPlayerBridge.kt), [replica_audio_handler.dart](apps/replica/lib/playback/replica_audio_handler.dart): `AudioServiceActivity`의 캐시된 `FlutterEngine`에 새 `MainActivity`가 다시 붙을 때 네이티브 플레이어가 비어 있는데도 Dart가 `_hasLoadedCurrentTrack = true`를 유지해 재생이 무시되던 버그를 수정했다. `attach()` 시 `reset` 메시지를 보내 상태를 초기화하고, `play` 호출 시 로드된 음원이 없으면 `false`를 반환해 `ReplicaPlaybackController.resume()`이 현재 곡을 저장된 위치에서 다시 로드하도록 했다.
- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 음악 탭 메인 목록(`_buildLibraryPane`)을 홈 피드와 동일한 `ListView.builder` 기반 지연 렌더링(`key: library-music-feed`, `cacheExtent: 600`, 섹션별 `RepaintBoundary`, `AlwaysScrollableScrollPhysics`)으로 전환하고 내비게이터 키(`tab-library-nav`)를 지정했다. 코드상 별도의 관성 차단 `ScrollPhysics`는 없었으며, 전체 셸프를 한 번에 빌드하던 `ListView` 구조를 홈 피드와 맞췄다.
- [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt): `volumeControlStream = AudioManager.STREAM_MUSIC`을 지정하고 삼성 미세 볼륨(`semGetFineVolume`/`semSetFineVolume`)의 `maxFine` 계산에서 `maxVol >= 100`일 때 중복 10배 계산을 방지했다. 물리 볼륨 버튼의 5단위→10단위 변화는 앱이 볼륨을 가로채지 않으며 OS/블루투스 절대 볼륨 또는 Sound Assistant 매핑 영향 가능성이 크다.
- 화질 전환 옵션 A(`setPlaybackQualityRange("auto", q)` / `mse.ts` `remove` 완화)는 외부 원본 서브모듈(`vendor/YMusicV4`, `ymusic-io/YMusicV4.git`) 수정이 필요해 포크 없이는 커밋·푸시할 수 없어 이번 배포에서 제외했다.
- [audio_interruption_test.dart](apps/replica/test/audio_interruption_test.dart)에 미로드 `play` 예외 및 `reset` 이벤트 회귀 테스트를 추가했고 앱 버전을 `0.27.25+100`으로 올렸다.
- `./scripts/check-android.ps1`(포맷 0건 변경, 분석 경고 없음, Flutter 테스트 136건 통과, Release APK 빌드) 통과를 확인했다.
- `v0.27.25` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.25`, 커밋 `a30b019`)를 게시했고 `Replica-0.27.25-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`f7af342e64045342c17584f877d7cd3a1b0aa4ead274f807164d18ec97076f8b`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 음악 재개, 음악 탭 스크롤 관성 체감, 삼성 Sound Assistant 5단위 볼륨 동작 및 기존 앱 위 업데이트 설치는 미검증이다.

## 0.27.24 화면 회전 수정·화질 적용 보강·화질 전환 유예 롤백

- [FullscreenLandscapeOrientation.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/FullscreenLandscapeOrientation.kt), [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt): 전체화면 종료 직후 비동기 회전 중 센서 이벤트로 가로모드에 다시 고정되던 레이스 컨디션을 수정했다. `resolveSameAxis180Flip`이 현재 안정된 방향과 같은 값은 반환하지 않도록 하고, 전체화면 종료 가드(`800ms`)를 추가했다. 바형/폴드 커버(`sw < 600dp`)는 전체화면 영상 외 세로모드로 고정하고, 폴드8 내부(`sw >= 600dp`)는 가로·세로 탐색을 모두 허용한다.
- [InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt), [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart): 시청 중 Wi-Fi/모바일 기본 화질 설정 변경을 현재 영상에 즉시 반영한다. 영상 로드 직후와 수동 화질 선택 시 실제 화질(`actualQuality`)이 목표 화질과 다르면 `MsePlayer.setConfig`에 화질 요청을 재전송한다. 고정 화질 선택 시에도 실제 화질이 다르면 `720p (현재 1080p)` 형식으로 함께 표시한다.
- [InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt): `0.27.21`에서 추가한 화질 전환 유예 로직(`QUALITY_SWITCH_GRACE_MS`, 버퍼링 스피너 숨김 및 자동 `play()` 재시도)을 제거해 이전 상태로 되돌렸다. 실제 무중단 전환(기존 버퍼 유지 + 뒷구간 프리스트리밍)은 `vendor/YMusicV4` 네이티브 엔진(`mse_ffmpeg.c`) 수정이 필요해 보류했다.
- `./scripts/check-android.ps1`(포맷 0건 변경, 분석 경고 없음, Flutter 테스트 134건 통과, Release APK 빌드)과 Android Kotlin 단위 테스트(`FullscreenLandscapeOrientationTest`, `VideoQualityPolicyTest`) 통과를 확인했고 앱 버전을 `0.27.24+99`로 올렸다.
- `v0.27.24` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.24`, 커밋 `7d5a853`)를 게시했고 `Replica-0.27.24-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`9d6fdcb182e3cc9e462600710b6e24b5e2801762017fac6cb69d8c868dfcf5c5`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 화면 회전, `base.js`의 화질 전환 로그(`actualQuality`), 기존 앱 위 업데이트 설치는 미검증이다.

## 0.27.23 전체 영상 영역 탐색 미리보기

- [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart): 재생바 드래그 중 작은 미리보기 창 대신 영상 영역 전체에 스토리보드 프레임(`FilterQuality.medium`)과 반투명 검은색 오버레이(`#61000000`)를 표시하도록 변경했다.
- `dart format`, `flutter analyze`, `video_seek_preview_test.dart`, `video_player_controls_test.dart`(13건) 통과를 확인했고 앱 버전을 `0.27.23+98`로 올렸다.
- `v0.27.23` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.23`, 커밋 `fac0836`)를 게시했고 `Replica-0.27.23-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`002d072039de896d70491d244e19d1c4207413ca3b8954a76a44407b23dcf404`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 탐색 미리보기 렌더링과 업데이트 설치는 미검증이다.

## 0.27.22 항시 180도 회전·탐색 미리보기·실시간 챕터 표시

- [FullscreenLandscapeOrientation.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/FullscreenLandscapeOrientation.kt), [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt): 회전 잠금 상태에서도 현재 화면 축의 180도 회전을 항시 허용한다. 바형/폴드 커버 세로(`sw < 600dp`)는 제외하고, 폴드8 내부(`sw >= 600dp`)와 가로 화면에서는 90도 전환 없이 180도만 회전한다. 시스템 자동 회전이 켜지면 즉시 `UNSPECIFIED`로 복원한다.
- [InnertubeSupplement.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/InnertubeSupplement.kt), [ReplicaBackend.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ReplicaBackend.kt), [video_storyboard.dart](apps/replica/lib/models/video_storyboard.dart), [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart): `video_storyboard`로 유튜브 스토리보드 스펙을 받아 재생바 드래그 중 미리보기 썸네일과 시간·챕터를 표시하고, 드래그 중에도 챕터 버튼 문구가 실시간으로 갱신되도록 수정했다.
- [video_seek_preview_test.dart](apps/replica/test/video_seek_preview_test.dart)와 [FullscreenLandscapeOrientationTest.kt](apps/replica/android/app/src/test/kotlin/io/replicamedia/replica/FullscreenLandscapeOrientationTest.kt) 단위·위젯 테스트를 추가했고 앱 버전을 `0.27.22+97`로 올렸다.
- `v0.27.22` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.22`, 커밋 `6467b0b`)를 게시했고 `Replica-0.27.22-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`dfccc8bc228a1cea0722fc9264017752cb3b53edc73152fc318471ff8ca967f6`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 180도 항시 회전, 스토리보드 미리보기 렌더링과 업데이트 설치는 미검증이다.

## 0.27.21 영상 네트워크 복구·끊김 없는 화질 전환·자동(화질) 추가

- [InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt), [VideoQualityPolicy.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/VideoQualityPolicy.kt): `ConnectivityManager.NetworkCallback`으로 네트워크 전환과 복구를 감지해 최초 로딩·재생 오류 시 자동 재시도(오프라인 시 대기 후 자동 복구)를 수행한다. 화질 변경 시 재생 유지 및 버퍼링 스피너 유예 구간으로 끊김 없이 전환한다.
- 영상 영역의 실제 표시 해상도(`widthDp`, `heightDp`, `dpr`, 영상 비율) 기준으로 최적 화질을 계산하는 `자동 (화질)`(`auto_resolution`) 모드를 추가했고, 가로·세로·PiP·폴드 내부/외부 전환 시 자동으로 재계산한다.
- 시청 중 Wi-Fi↔모바일 데이터 전환 시 설정된 네트워크별 기본 화질로 자동 전환하며, 설정 화면 변경 사항도 재생 중인 영상에 반영한다.
- [VideoQualityPolicyTest.kt](apps/replica/android/app/src/test/kotlin/io/replicamedia/replica/VideoQualityPolicyTest.kt) 단위 테스트를 추가했고 앱 버전을 `0.27.21+96`으로 올렸다.
- `v0.27.21` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.21`, 커밋 `4a66b2f`)를 게시했고 `Replica-0.27.21-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`5f56c0c00cd7594a15171b89a5b87025b9da1ce15934a379672266d5678752bf`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 네트워크 전환, 화질 전환 체감, 폴드8 내부/외부·PiP 자동(화질) 동작과 업데이트 설치는 미검증이다.

## 0.27.20 탐색 응답 개선과 댓글 대각선 표시 우회

- 구독 채널 6개의 피드와 스크롤 위치를 보관하고 계정 전환 시 비운다. 검색 재제출은 진행 중인 요청을 공유하고 갱신 중 기존 결과를 유지한다. 다음 페이지는 새 항목의 ID만 색인에 추가한다. 영상에서 채널 주소를 조회하는 동안 채널 이름과 로딩 화면을 먼저 표시한다.
- Android에서 Impeller를 비활성화했다. 기존 배포판의 Impeller OpenGLES 로그와 새 배포판의 opt-out 로그를 Android 15 x86_64 에뮬레이터에서 확인했다. 원인 확정이나 실기기 해결 확인은 아니다.
- Android 검사 스크립트와 추가한 동일 검색 회귀 테스트가 통과했다. 구독 A → B → A에서 채널 조회 2회, 같은 검색 재제출 중 기존 결과 유지와 중복 요청 생략을 확인했다. 에뮬레이터에서 0.27.19 위에 서명된 0.27.20+95를 설치하고 앱 시작과 실제 검색 결과 표시를 확인했다.
- 다음 검증은 증상이 발생한 기기의 같은 답글을 스크롤하며 대각선 발생 횟수를 비교하는 것이다. Fold8 커버·내부 세로·가로, 렌더러 변경에 따른 프레임 시간과 실제 오디오·영상 품질은 미검증이다. 내부 데이터 형식 변경은 없다.

## 0.27.19 음악 다음 곡 준비와 셔플 최적화

- 한 곡 반복 중이거나 반복을 끈 대기열의 마지막 곡에서는 다음 곡 다운로드를 예약하지 않는다. 전체 반복에서는 첫 곡을 준비한다. 이미 저장한 곡은 예약 타이머도 만들지 않는다.
- 셔플 중 사용자가 ‘다음에 재생’을 지정하면 그 곡을 준비한다. 다운로드 예약이 실행되기 전에 반복·셔플 설정을 바꾸거나 대기열에서 곡을 삭제하면 다음 후보를 다시 결정한다. 이미 시작된 다운로드는 완료할 수 있다.
- 셔플 후보를 초기화하거나 다음 곡을 추첨할 때 후보 수만큼의 임시 리스트를 만들던 경로를 제거했다.
- 회귀 테스트에서 반복 해제·한 곡 반복 시 마지막 곡의 사전 요청 0회, 전체 반복 복귀 시 첫 곡 요청 1회를 확인했다. 셔플에서 다음 곡을 지정·삭제한 뒤 남은 지정 곡만 요청하는 경우와 저장된 곡을 건너뛰는 경우도 확인했다.
- `./scripts/check-android.ps1`에서 포맷 검사, 정적 분석, Flutter 테스트 131개, Release 빌드와 APK 서명·버전 검사를 통과했다.
- `v0.27.19` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.19`, 커밋 `df3fd3e`)를 게시했고 `Replica-0.27.19-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`76099a261c0c14190a2716634dd98efb32366ac329a9cd76df77e95bfda7511e`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 Fold8 재생 전환과 실제 네트워크 사용량, 곡 사이 대기 시간은 미측정이다. 다음 기기 검증은 원격 음악 재생목록에서 셔플 중 미저장 곡을 ‘다음에 재생’으로 지정한 뒤 실제 다운로드와 곡 전환을 확인하는 것이다.

## 0.27.18 음악 재생 상태 저장과 시스템 알림 갱신 최적화

- 대기열 파일을 쓸 때 현재 곡과 위치도 함께 저장한다. 이후 같은 대기열에서 곡이나 위치가 바뀔 때만 위치 파일을 쓴다. 마지막으로 쓰기에 성공한 상태를 기준으로 판단하며 저장 경로가 달라지면 대기열부터 쓴다. 기존 파일 형식과 저장 주기는 유지한다.
- 음악을 일시정지하거나 탐색할 때 시스템 미디어 세션의 곡 ID, 제목, 아티스트, 재생 시간, 표지 URI가 같으면 곡 정보 재발행을 생략한다. 재생 버튼 상태와 탐색 위치는 별도로 전달한다.
- 200ms 간격으로 위치를 12번 갱신하는 테스트에서 대기열 파일 쓰기 1회, 위치 파일 쓰기 1회로 마지막 위치 2400ms를 복원했다. 기존에는 위치 파일을 2회 썼다. 같은 상태의 동시 저장과 저장 경로 변경, 재생 시간과 표지 변경도 테스트했다.
- `./scripts/check-android.ps1`에서 포맷 검사, 정적 분석, Flutter 테스트 129개, Release 빌드, APK 서명·버전 검사를 통과했다.
- 연결된 Android 기기가 없어 Fold8 화면 전환, 실제 오디오 출력과 알림 조작 지연은 미측정이다. 다음 기기 검증은 음악 재생 중 탐색·일시정지 후 잠금 화면의 위치와 표지가 맞는지 확인하는 것이다.

## 0.27.17 음악 큐 종료와 재생 중 오류 복구

- 전체 반복을 켜고 한 곡만 재생하면 곡 끝에서 멈추던 조건을 수정했다. 셔플 중 원격 재생목록의 다음 페이지가 도착하면 새 곡도 현재 회차의 남은 후보에 추가한다. 이미 들은 곡과 셔플 이력은 유지한다.
- 재생 준비가 끝난 뒤 엔진에서 오류가 오면 준비 상태를 해제한다. 다시 재생을 누르면 마지막으로 확인한 위치에서 음원 파일을 다시 연다.
- `music_queue_completion_test.dart`에서 단일 곡 전체 반복과 반복 해제, 셔플 중 다음 페이지 추가, 엔진 오류 후 위치 복원을 확인한다. 내부 데이터 형식 변경은 없다.
- `./scripts/check-android.ps1`을 실행해 포맷 검사, 정적 분석, Flutter 테스트 127개, Release 빌드와 APK 서명·버전 검사를 통과했다.
- 다음 기기 검증은 저장된 곡을 재생하면서 Wi-Fi를 끄고, 멈춘 시점의 엔진 오류와 오디오 포커스 이벤트를 함께 확인하는 것이다. 연결된 Android 기기가 없어 실제 오디오 출력, 화면 복귀 및 Fold8 접기·회전 전후 세션 유지는 미검증이다.

## 0.27.16 로컬 음악 중단 조사와 자동 재개 수정

- 제보 증상은 로컬 음악 재생 중 Wi-Fi 연결이 끊기면 소리와 재생 시간이 함께 멈추며, 재생 위치를 옮기면 다시 재생되는 것이다. 연결된 Android 기기가 없어 이 증상을 직접 재현하지 못했다. Wi-Fi 해제를 구독해 음악을 정지하는 코드는 없으며, 로컬 파일은 YMusicV4 `LocalPlayer`에 전달한다.
- `YMusicPlayerBackend`에서 일시적인 오디오 인터럽트가 시작되면 `pause()`가 자동 재개 플래그까지 지우는 오류를 발견했다. 시스템 인터럽트의 일시정지는 플래그를 보존하도록 수정했다. 사용자 일시정지·정지와 이어폰 분리는 자동 재개를 취소한다. 이 오류가 제보 증상의 원인인지는 확정하지 않았다.
- `audio_interruption_test.dart`에서 재생 권한 복원, 사용자 일시정지·정지, 이어폰 분리, 영구 권한 손실, 기존 일시정지 상태를 검증하는 회귀 테스트 6개가 통과했다. 앱 버전은 `0.27.16+91`이며 내부 데이터 형식 변경은 없다.
- `./scripts/check-android.ps1` 종료 코드 0을 확인했다. 의존성 복원, Dart 포맷 검사(64개 파일, 변경 없음), 정적 분석, Flutter 테스트 124개, Release 빌드, 배포 서명·패키지 ID·버전 검사를 통과했다. 산출물은 `dist/Replica-0.27.16-release.apk`와 `.sha256`이며 SHA-256은 `369f9fefdb954ac8d37d74e897ed5a3918223be2b9dca44acb585dd02dc47060`이다. `git diff --check`도 통과했다.
- 다음 시작점은 실기기에서 저장된 곡 재생 중 Wi-Fi를 해제하고, 멈춘 순간의 오디오 포커스 이벤트·플레이어 상태·재생 위치를 수집하는 것이다. 블루투스 사용 여부는 아직 확인되지 않았다. Fold8 커버·내부 세로·가로, 접기·펼치기와 회전 전후 세션 유지, 실제 오디오 출력·화면 복귀·출력 중단은 미검증이다. 에뮬레이터로 대체한 기기 검증도 없다.
- `v0.27.16` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.16`, 커밋 `8cdb7ec`)를 게시했고 `Replica-0.27.16-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`369f9fefdb954ac8d37d74e897ed5a3918223be2b9dca44acb585dd02dc47060`) 및 최신 릴리스 반영을 확인했다.

## 0.27.15 홈 피드 새로고침 버그 수정

- [ReplicaBackend.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ReplicaBackend.kt), [InnertubeSupplement.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/InnertubeSupplement.kt): `home_feed` 요청의 `refresh` 값을 `fetchHomeFeed`로 전달하고, 새로고침 시 `GET https://www.youtube.com/?hl=ko&gl=KR`(`Cache-Control: no-cache`)의 `ytInitialData`를 파싱해 최신 홈 피드를 반환하도록 수정했다. 실패 시에도 `visitorData`를 생략한 `no-cache` `browse` 요청으로 폴백한다.
- [InnertubeSupplementTest.kt](apps/replica/android/replica-backend/src/test/kotlin/io/replicamedia/replica/backend/InnertubeSupplementTest.kt) 단위 테스트를 추가해 `:replica-backend:test` 통과를 확인했다.
- 앱 버전을 `0.27.15+90`으로 올리고 [0.27.15 릴리스 노트](docs/releases/0.27.15.md)를 작성했다.
- `v0.27.15` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.15`, 커밋 `ae0382f`)를 게시했고 `Replica-0.27.15-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`7105add57d603e45c17b5ff5fabf0ec029b08da4f5270ea16e50f4bc9e928f48`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 홈 피드 새로고침, 기존 앱 위 업데이트 설치와 앱 내 업데이트 흐름은 미검증이다.

## 0.27.14 성능 조사 항목 일괄 최적화

- [performance-investigation.md](performance-investigation.md)의 1~5절 개선 항목을 적용했다: 홈 피드 중복 병합 생략·카드 메타데이터 캐시·아바타 동시성 제한, 댓글 `overscroll: false`·목록 평탄화 캐시, 이어보기 최초 `startPositionMs` 전달, 원격 재생목록 첫 페이지 즉시 재생, 영상 저장 시트 즉시 표시·중복 탭 방지, M4A 표지 병행 조회, `_bootstrap` 오류 로그 지연 초기화, 채널 구독 요청 키 분리·프리페치 확대·탭 복사 제거, 추천 국가 메모리 캐시, 대기열 44dp `decodeHeight`·작은 커버 제공 URL 우선, 댓글 조회 시 미디어 세션 재발행 생략, 영상 현재 위치 파일(`video_watch_position.json`) 분리.
- [performance_optimizations_test.dart](apps/replica/test/performance_optimizations_test.dart) 단위·위젯 테스트 5건을 추가해 `dart format`, `flutter analyze`, `flutter test`(118건) 및 `:replica-backend:test`, `:app:testDebugUnitTest` 통과를 확인했다.
- 앱 버전을 `0.27.14+89`로 올리고 [0.27.14 릴리스 노트](docs/releases/0.27.14.md)를 작성했다.
- `v0.27.14` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.14`, 커밋 `716e918`)를 게시했고 `Replica-0.27.14-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`fbc2b1e84bef15b48a6a6b298bdde531a91b2f87517ac0f9c64a2933f6fe11b9`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 프레임 시간 측정, 댓글 대각선 왜곡 실기기 재현, 기존 앱 위 업데이트 설치와 앱 내 업데이트 흐름은 미검증이다.

## 0.27.13 전체화면 가로모드 180도 회전 지원

- [FullscreenLandscapeOrientation.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/FullscreenLandscapeOrientation.kt), [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt): 전체화면 가로모드에서 `OrientationEventListener`로 가속도 센서 각도를 감지해 `SCREEN_ORIENTATION_LANDSCAPE`와 `SCREEN_ORIENTATION_REVERSE_LANDSCAPE`를 전환한다. 기기 회전 잠금 설정과 무관하게 180도 가로 회전이 동작한다.
- [FullscreenLandscapeOrientationTest.kt](apps/replica/android/app/src/test/kotlin/io/replicamedia/replica/FullscreenLandscapeOrientationTest.kt): 기본 방향 판별, 초기 가로 방향 유지, 세로형·가로형 기기 180도 회전 판정 단위 테스트 4건을 추가했고 `:app:testDebugUnitTest`를 통과했다.
- 앱 버전을 `0.27.13+88`로 올리고 [0.27.13 릴리스 노트](docs/releases/0.27.13.md)를 작성했다. 내부 데이터 형식 변경은 없다.
- `v0.27.13` 릴리스(`https://github.com/tyt0815/Replica/releases/tag/v0.27.13`, 커밋 `fc1030b`)를 게시했고 `Replica-0.27.13-release.apk`와 `.sha256`의 게시본 다운로드 SHA-256(`299398775d00cd8d37c3991a1905b0728827e8886ad6529b41fccd27165db249`) 및 최신 릴리스 반영을 확인했다.
- 연결된 Android 기기가 없어 실기기 180도 회전, Fold8 커버·내부 세로·가로, 기존 앱 위 업데이트 설치와 앱 내 업데이트 흐름은 미검증이다.

## 0.27.12 배포 자동화

- `scripts/release-android.ps1`이 Git 자격 증명 관리자의 기존 GitHub HTTPS 인증과 REST API로 초안 생성, APK·체크섬 업로드, 게시 전후 다운로드 검증과 최신 릴리스 확인을 수행한다. GitHub CLI 의존성을 제거했다. 기존 정식 릴리스의 덮어쓰기는 거부한다.
- Flutter와 SDK가 다른 폴더에 설치된 환경에서 Android SDK, JDK, NDK와 MinGW를 각각 탐색하도록 빌드 스크립트를 수정했다.
- Git 원격 동기화, 기존 Git 인증의 API 접근, PowerShell 구문 분석과 `git diff --check`를 확인했다. Android 정적 분석과 Flutter 테스트 113개는 통과했다. 수정한 빌드 스크립트로 Release APK를 다시 검증하고 있다.
- 연결된 Android 기기가 없어 Fold8 커버·내부 세로·가로, 기존 앱 위 업데이트 설치, 실제 재생과 앱 내 업데이트 흐름은 미검증이다. 앱 버전은 기존 미배포 버전 `0.27.12+87`을 사용한다. 내부 데이터 형식 변경은 없다.
- 다음 시작점은 릴리스 스크립트 실행과 게시본 APK의 SHA-256 대조 결과 기록이다.

## 0.27.12 음악 재생목록 선택 최적화

- 보관함 원본 목록과 코어가 같으면 표시할 재생목록 필터 결과를 재사용한다. 여러 곡을 추가하는 창은 한 스크롤 영역에서 화면 주변의 저장 위치 행을 생성한다.
- Android 검사 통과. 정적 분석, 테스트 113개, Release APK 검증 완료. 재생목록 32개 테스트에서 상세 진입부터 마지막 저장 위치 선택까지 추가 필터 호출이 0회였으며 저장 뒤 대상 목록의 곡 ID를 확인했다.
- Android 15 x86_64 Release 에뮬레이터 360×840에서 저장된 곡 상세, 길게 눌러 편집, 한 곡 추가 창의 빈 목록 안내와 새 재생목록 버튼을 확인했다. Fold8 실기기 프레임 시간은 미측정이다.

## 0.27.11 음악 추천과 구독 목록 렌더링

- 음악 추천 섹션의 미사용 곡 대기열 생성을 제거했다. 보관함에 표시할 재생목록 필터링은 음악 탭 빌더에서 실행한다. 모든 구독 채널 화면은 보이는 범위와 스크롤 캐시 범위의 행을 생성한다.
- Android 검사 통과. 정적 분석, Flutter 테스트 112개, Release APK 검증 완료. 구독 채널 24개 위젯 테스트에서 첫 화면과 스크롤 후 마지막 행·버튼을 확인했다.
- Android 15 x86_64 에뮬레이터 360×840에서 Release 설치와 음악 탭 추천 섹션 스크롤을 확인했다. 실제 계정의 구독 목록과 Fold8 실기기 프레임 시간은 미검증이다.

## 0.27.10 영상 자막과 피드 카드 갱신

- 자막 문구 변경은 자막 표시 영역에 전달한다. 피드의 채널 사진이 도착하면 아바타만 갱신하며 채널을 열 때 최신 사진을 읽는다. 챕터 선택창은 열 때 현재 챕터를 한 번 조회한다.
- Android 검사 통과. 정적 분석과 기존 테스트 110개, 추가 자막 위젯 테스트 1개, Release APK 검증 완료. 테스트에서 자막 교체·삭제, 재생 버튼 유지, 사진 변경 후 카드 제목 유지를 확인했다.
- Android 15 x86_64 에뮬레이터 360×840에서 Release APK 업데이트 설치, 홈 진입과 스크롤 후 다음 카드 표시를 확인했다. 실제 영상 자막과 챕터 선택, Fold8 실기기 프레임 시간은 미검증이다.

## 0.27.9 재생목록 상세와 분할 너비 조절

- 음악·계정 재생목록 표지 대표색이 도착하면 해당 헤더만 갱신한다. 음악 상세의 총 재생 시간은 곡 목록 인스턴스별로 재사용한다.
- 분할선 이동 중 너비 변경을 분할 레이아웃에 전달한다. 작업 영역에 영상 PiP가 있으면 하단 여백도 너비에 맞게 갱신한다.
- Android 검사 스크립트 통과. 정적 분석, 테스트 110개, Release APK 검증 완료. Fold 8 네 가지 화면 크기의 위젯 테스트에서 손을 떼기 전 너비 반영과 드래그 중 앱 루트 위젯 재사용, 종료 후 너비 저장을 확인했다. Fold8 실기기 프레임 시간은 미측정이다.

## 0.27.8 채널 스크롤과 영상 탐색

- 채널 영상은 섹션 안에서 항목별로 한 번 변환한다. 일반 영상 더보기와 Shorts에서 사용하는 섹션 영상 목록은 처음 요청할 때 만들고 재사용한다.
- 탐색바 드래그 위치는 슬라이더와 시간 표시에 전달한다. 위젯 테스트에서 네이티브 위치가 들어와도 미리보기를 유지하고 손을 떼면 한 번만 탐색하는 것을 확인했다.
- Android 검사 스크립트 통과. 포맷, 정적 분석, Flutter 테스트 110개 및 0.27.8+83 Release APK 검증 완료. 다음 확인 대상은 Fold8에서 채널 스크롤과 탐색바 드래그 전후 프레임 시간이다.

## 0.27.7 배포 결과

- [v0.27.7](https://github.com/tyt0815/Replica/releases/tag/v0.27.7)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `063a9b6`, 앱 버전은 `0.27.7+82`이다.
- `279130e`~`063a9b6` 변경(추천 채널 사진 개별 `ValueNotifier` 구독 + `SliverList.builder`, 댓글 답글 행 단위 평탄화·지연 생성, 답글 멘션 O(1) 조회·타임스탬프 링크 재사용, 홈·Shorts 혼합 목록 캐시, 채널 게시물 사진 `ResizeImage` 공급자 공유, 추천 음악 재생목록 O(1) 다운로드 인덱스 조회)을 포함했다.
- `./scripts/release-android.ps1` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 109개·Release 빌드·서명·패키지 검사·태그(`v0.27.7`) 푸시·릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.27.7-release.apk`(26.9MB)와 `Replica-0.27.7-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `a047eec85a0e88e5b8001a5df547f1ae9bbd0223c36b17b3f10b7cc98ebf2400`로 일치했다.
- 미검증 항목: 연결된 Android 기기가 없어 Fold8 커버·내부 세로·가로 실기기 재현, 프레임 시간 실측, 기존 설치본 위 업데이트 설치 및 앱 내 GitHub Release 업데이트 흐름은 미검증이다.

## 0.27.7 홈 피드 목록 재사용

- 영상이나 Shorts 선반이 교체될 때 홈 혼합 목록을 무효화한다. 다른 상태로 화면이 갱신되면 동일 목록을 재사용한다.
- Windows Dart 합성 영상 2,000개·선반 41개에서 동일 목록 100회 조회의 51회 중앙값은 기존 2.565ms, 변경 0.003ms였다. 페이지 추가, 동일 위치 선반 추가, 목록 유지·초기화 결과가 기존 순서와 일치했다.
- Android 검사 스크립트 통과. Android 15 x86_64 Release에서 홈 스크롤 및 음악 탭 전환 후 홈 복귀를 확인했다. Fold8 실기기 프레임 시간은 미측정이다.

## 0.27.6 댓글 및 답글 성능 개선

- 답글은 작성자별 최근 그룹을 조회한다. 댓글과 설명의 타임스탬프·해시태그 파싱 및 탭 인식기는 본문과 테마 밝기가 같으면 재사용한다.
- Windows Dart에서 합성 답글 1,000개(절반 멘션), 준비 12회 후 51회 중앙값은 기존 1.071ms, 변경 0.289ms였다. 그룹 및 순서가 일치했다. Android 검사 스크립트 통과. Android 15 x86_64 Release 에뮬레이터에서 실제 답글 44개 항목 펼치기와 스크롤을 확인했다. Fold8 실기기 FPS는 미측정이다.

## 0.27.5 배포 결과

- [v0.27.5](https://github.com/tyt0815/Replica/releases/tag/v0.27.5)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `0b81ad5`, 앱 버전은 `0.27.5+80`이다.
- `1587a72`~`0b81ad5` 변경(첫 화면 시청 기록 비동기 복원·LRU, 음악 대기열 전환 최적화, 영상 중앙 30% 즉시 탭·탐색 피드백 정리, 영상창 즉시 표시·비동기 준비, 피드 1화면 앞 프리페치, 저장 위치 창 지연 로딩·큰 글꼴 배율 대응, 채널 아바타 `ValueNotifier` 해제, 댓글 스크롤 클리핑·답글 연결선 그리기 범위 축소)을 포함했다.
- `./scripts/release-android.ps1` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 107개·Release 빌드·서명·패키지 검사·태그(`v0.27.5`) 푸시·릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.27.5-release.apk`(26.9MB)와 `Replica-0.27.5-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `5c399db7a1343d8046f5f9a8271b1576f25d5e4e83025ddbf1bbc97e91680c28`로 일치했다.
- 미검증 항목: 연결된 Android 기기가 없어 Fold8 커버·내부 세로·가로 실기기 재현, 기존 설치본 위 업데이트 설치 및 앱 내 GitHub Release 업데이트 흐름은 미검증이다.

## 0.27.5 댓글 스크롤 렌더링 완화

- 댓글 패널 전체의 둥근 클리핑을 제거하고 답글 연결선 페인터를 왼쪽 72dp에 한정했다. 연결선이 없는 행은 페인터를 만들지 않는다.
- Android 검사 스크립트 통과. 정적 분석, 테스트 107개, Release APK 검증 완료. Android 15 x86_64 에뮬레이터 360×840에서 기존판 및 수정판 각각 스크롤 중 18장면을 표본 검사했다. 긴 검은 대각선은 두 버전 모두 포착되지 않아 직접 원인과 실기기 개선 여부는 미확정이다. 다음 확인 대상은 증상이 발생한 기기의 스크롤 녹화다.

## 0.27.4 영상 UI 반응 개선

- 중앙 30% 탭은 즉시 컨트롤을 전환한다. 영상창을 먼저 열고 네트워크 화질 및 이어보기 준비 뒤 네이티브 재생을 시작한다. 영상 피드는 한 화면 앞에서 다음 페이지를 요청한다. 음악 저장 위치 창은 표시할 행부터 포함 여부를 확인한다.
- Android 검사 스크립트 통과. Android 15 x86_64 Release APK에서 홈 영상 선택, 재생, 중앙 탭 컨트롤, 우측 더블탭 +10초를 확인했다. 360×840, 840×360, 710×840, 840×710 화면을 캡처했다. 실계정 저장 위치 및 페이지 로딩 지연 전후 실측, Fold8 실기기 검증은 남아 있다.

## 0.27.3 시작 및 재생 성능 개선

- 시청 기록을 비동기로 복원하고 영상 열기에서 이어보기 위치를 기다린다. 기존 JSON을 읽으며 최근 500건을 유지해 주기적 저장 시 정렬을 제거했다.
- 음악 대기열 내부 이동에서 기존 목록과 인덱스를 재사용하고 동일한 다운로드 정보의 교체를 생략한다.
- Android 검사 스크립트로 포맷, 정적 분석, Flutter 테스트, Release APK 검증을 통과했다. 다음 검증은 Fold8에서 첫 화면 표시 시간, 긴 대기열의 곡 전환 시간과 영상 기록 저장 중 프레임 시간 비교다. 연결된 기기가 없어 실측은 미진행이다.

## 0.27.2 배포 결과

- [v0.27.2](https://github.com/tyt0815/Replica/releases/tag/v0.27.2)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `d4a444f`, 앱 버전은 `0.27.2+77`이다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart), [video_watch_session.dart](../apps/replica/lib/ui/video_watch_session.dart), [video_timestamp_text.dart](../apps/replica/lib/ui/video_timestamp_text.dart), [video_comments_panel.dart](../apps/replica/lib/ui/video_comments_panel.dart): 음악·채널 탭 재생목록 전환 투명화 수정, 재생목록 자동 넘김 및 미디어 세션 이전/다음 이동 시 PiP 유지, 재생목록 영상 이어보기 설정 무관 자동 다음 영상 이동, 음악 트랙 목록·재생창 세로 `...` 메뉴 `채널 열기` 추가, 댓글 목록 `Text.rich` 전환 및 트리 페인터 클리핑으로 스크롤 렌더링 깨짐을 수정했다.
- `./scripts/release-android.ps1` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 107개·Release 빌드·서명·패키지 검사·태그(`v0.27.2`) 푸시·릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.27.2-release.apk`(26.9MB)와 `Replica-0.27.2-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `11fd0103bb11b6ed1a5d36d1807565b070b778a063330e8b2bb7b54579263aeb`로 일치했다.
- 미검증 항목: 연결된 Android 기기가 없어 Fold8 커버·내부 세로·가로 실기기 재현, 기존 설치본 위 업데이트 설치 및 앱 내 GitHub Release 업데이트 흐름은 미검증이다.

## 0.27.2 음악 화면 성능 개선

- 재생 대기열이 교체될 때 총시간을 계산한다. 모든 곡 화면의 다운로드 중 목록은 보관함 인덱스를 조회한다.
- Android 검사 스크립트로 포맷, 정적 분석, 테스트와 Release 빌드를 통과했다. 연결된 기기가 없어 Fold8 프레임 시간은 미측정이다. 다음 검증은 대규모 대기열과 보관함의 실기기 프레임 시간 비교다.

## 0.27.1 피드 성능 개선

- 채널 아바타 변경을 해당 채널 카드에 전달한다. Shorts 선반이 없는 피드는 원본 목록을 사용하고 페이지 응답은 보관함 ID 인덱스를 재사용한다.
- Android 검사 스크립트로 포맷, 정적 분석, 테스트 105개, Release APK 빌드와 패키지 검사를 통과했다.
- 연결된 기기가 없어 Fold8 화면별 프레임 시간은 미측정이다. 다음 검증은 긴 홈 피드 스크롤의 전후 비교다.

## 0.27.0 배포 결과

- [v0.27.0](https://github.com/tyt0815/Replica/releases/tag/v0.27.0)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `2a4d3a0`, 앱 버전은 `0.27.0+75`이다.
- [MainActivity.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt), [replica_audio_handler.dart](../apps/replica/lib/playback/replica_audio_handler.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart), [video_watch_session.dart](../apps/replica/lib/ui/video_watch_session.dart), [main.dart](../apps/replica/lib/main.dart), [video_watch_session_test.dart](../apps/replica/test/video_watch_session_test.dart): 백그라운드 전환(`onStop`, `AppLifecycleState.paused`) 시 강제 일시정지를 제거하고 영상 재생을 `ReplicaAudioServiceHandler`(`MediaSession` + 포그라운드 미디어 서비스)에 연동해 화면 잠금 백그라운드 재생과 잠금화면·알림창 컨트롤을 지원한다.
- [video_player_controls.dart](../apps/replica/lib/ui/video_player_controls.dart), [video_feed_card.dart](../apps/replica/lib/ui/video_feed_card.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart), [video_player_controls_test.dart](../apps/replica/test/video_player_controls_test.dart): 영상 컨트롤 줄 높이 `28dp`(전체화면 버튼 내부 아이콘 `22dp` 고정), 전체화면 상단 여백 `35dp`(`2배속` 배지 포함), 전체화면 재생바 하단 여백 `25dp`, 전체화면 컨트롤 줄 하단 여백 `55dp`, 상단 그라데이션 높이 `100dp`·시작 불투명도 `40%` 직선 선형 그라데이션으로 확정 반영하고 임시 `개발자 설정` 메뉴를 제거했다. 재생바 트랙은 불투명 회색(`#5A5A5A` / 버퍼 `#9E9E9E`)으로 변경했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.27.0.md` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 105개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.27.0-release.apk`(26.9MB)와 `Replica-0.27.0-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `189e5a17ef7edc69cf885be9f03c146420fa208c3e244f41771ab0df987e5920`로 일치했다.
- 연결된 실기기(`R5KLA02F9CR`)에 `Replica-0.27.0-release.apk` 설치(`Success`) 및 앱 실행까지 확인했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 장시간 화면 잠금 백그라운드 재생 및 앱 내 업데이트 설치는 미검증이다.

## 0.26.3 배포 결과

- [v0.26.3](https://github.com/tyt0815/Replica/releases/tag/v0.26.3)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `9ef8730`, 앱 버전은 `0.26.3+74`이다.
- [video_metadata.dart](../apps/replica/lib/models/video_metadata.dart), [video_watch_session.dart](../apps/replica/lib/ui/video_watch_session.dart), [video_watch_session_test.dart](../apps/replica/test/video_watch_session_test.dart): 한국어 `M월 D일 YYYY년` 게시일 파싱과 당일 영상 피드 시간(`1시간 전` 등) 유지 로직을 추가해 영상 재생창 게시일을 `1시간 전`, `1일 전`, `2일 전` 형식으로 통일했다.
- [video_feed_card.dart](../apps/replica/lib/ui/video_feed_card.dart), [video_player_controls.dart](../apps/replica/lib/ui/video_player_controls.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart), [video_player_controls_test.dart](../apps/replica/test/video_player_controls_test.dart): 영상 하단 컨트롤 줄(시간·챕터·전체화면 버튼) 높이와 지름을 하나의 고정 높이(`video_control_height`)로 통일하고, `설정 > 개발자 설정`에 **영상 컨트롤 줄 높이**, **전체화면 상단 여백**(`2배속` 배지 포함), **전체화면 재생바 하단 여백**, **전체화면 컨트롤 줄 하단 여백** 조절 항목을 추가했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.26.3.md` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 104개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.26.3-release.apk`(26.9MB)와 `Replica-0.26.3-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `c404628dffad6673ab968477cdceee6a2f0033de4a33e2951749d193c90a48bd`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 전체화면 여백·높이 체감 및 앱 내 업데이트 설치는 미검증이다.

## 0.26.2 배포 결과

- [v0.26.2](https://github.com/tyt0815/Replica/releases/tag/v0.26.2)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `96bbe4e`, 앱 버전은 `0.26.2+73`이다.
- [shorts.svg](../apps/replica/assets/branding/shorts.svg), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 홈 Shorts 선반의 아이콘을 전용 Shorts SVG(`assets/branding/shorts.svg`)로 교체했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.26.2.md` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 102개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.26.2-release.apk`(26.9MB)와 `Replica-0.26.2-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `c3df74d200234b3a7ec6d31276c936636dd29d2986b2a3b3a5e5206be887607b`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 SVG 렌더링 외형 및 앱 내 업데이트 설치는 미검증이다.

## 0.26.1 배포 결과

- [v0.26.1](https://github.com/tyt0815/Replica/releases/tag/v0.26.1)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `d6abc9b`, 앱 버전은 `0.26.1+72`이다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 분할 화면 핸들의 배경 캡슐을 제거해 세로 점(`⋮`)만 남겼다. 분할 화면 기본 탐색 창 너비를 `400dp`, 화면 간격을 `8dp`(터치 영역 `16dp`)로 조정하고, 길게 누르지 않고 즉시 좌우 드래그로 크기를 조절하도록 변경했다.
- [widget_test.dart](../apps/replica/test/widget_test.dart): 기본 `400dp`·간격 `8dp` 분할 배치와 즉시 드래그 크기 조절·저장 테스트를 갱신했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.26.1.md` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 102개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.26.1-release.apk`(26.5MB)와 `Replica-0.26.1-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `afac6c9faaface154361e3b6353593b8370110aae6e62b5032041466594351b5`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 핸들 즉시 드래그 체감 및 앱 내 업데이트 설치는 미검증이다.

## 0.26.0 배포 결과

- [v0.26.0](https://github.com/tyt0815/Replica/releases/tag/v0.26.0)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `1427266`, 앱 버전은 `0.26.0+71`이다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 분할 화면 사이 간격을 `15dp`로 고정하고, 중앙에 갤럭시 멀티태스킹 스타일의 세로 핸들(`⋮`, `split-divider-handle`)을 배치했다. 핸들을 길게 눌러 좌우 드래그하면 양쪽 창 너비가 실시간으로 조절되고 `app_settings.json`의 `split_workspace_width`에 저장되어 재실행 후에도 유지된다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart), [video_feed_card.dart](../apps/replica/lib/ui/video_feed_card.dart): 설정의 **고급** 카테고리와 관련 설정(`thumbnail_radius`, `split_center_gap`, `_NumberSettingWindow`)을 모두 제거하고 영상 썸네일 모서리 반경을 `5dp`로 고정했다.
- [widget_test.dart](../apps/replica/test/widget_test.dart): `15dp` 분할 핸들 표시·꾹 눌러 드래그 크기 조절·저장(`split_workspace_width`)·재시작 복원·고급 설정 제거·썸네일 `5dp` 모서리 검증을 갱신했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.26.0.md` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 102개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.26.0-release.apk`(26.5MB)와 `Replica-0.26.0-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `b23b444b3d45ab8568dd8a19df33fa35190628aaa02721be351679629f9e128b`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 분할 핸들 꾹 눌러 드래그 체감 및 앱 내 업데이트 설치는 미검증이다.

## 0.25.0 배포 결과

- [v0.25.0](https://github.com/tyt0815/Replica/releases/tag/v0.25.0)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `3268ff3`, 앱 버전은 `0.25.0+70`이다.
- [replica_window.dart](../apps/replica/lib/ui/replica_window.dart): `ReplicaWindowScope`, `showReplicaWindow`, `ReplicaWindowCard`, `ReplicaWindowActionBar`, `ReplicaActionWindow`를 도입해 모든 팝업 창이 예외 없이 호출한 창(작업 창·재생 창·전체 화면)의 하단 중앙에 뜨도록 통합했다. 하단 버튼 사이에 얇고 짧은 세로 구분선을 배치하고 라이트·다크 테마를 모두 지원한다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart), [video_player_controls.dart](../apps/replica/lib/ui/video_player_controls.dart), [channel_page.dart](../apps/replica/lib/ui/channel_page.dart), [replica_theme.dart](../apps/replica/lib/theme/replica_theme.dart): 앱 내 모든 `Dialog`·`AlertDialog`·`showDialog`·`_ReplicaDialog`·`_ReplicaAlertDialog`·`_DialogLayout` 구현과 고급 설정의 다이얼로그 크기·여백 항목(`dialog_max_height`, `dialog_min_height`, `dialog_horizontal_padding`) 및 `dialogTheme`를 제거했다. 기존 `app_settings.json`의 이전 키는 불러올 때 무시된다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 저장소 관리의 **저장 용량 제한** 설정을 숫자 텍스트 입력에서 `제한 없음`, `1 GB`~`1024 GB`(2배 단위) 단일 선택 목록으로 교체했다.
- [replica_window_test.dart](../apps/replica/test/replica_window_test.dart), [widget_test.dart](../apps/replica/test/widget_test.dart): 분할 화면 창 하단 중앙 정렬, 라이트·다크 모드 버튼 구분선 및 텍스트 색상, 다이얼로그 설정 제거, 저장 용량 제한 선택 목록 위젯 테스트를 추가·갱신했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.25.0.md` 종료 코드 0으로 포맷(62개 파일)·정적 분석·Flutter 테스트 102개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.25.0-release.apk`(26.5MB)와 `Replica-0.25.0-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `488fc88d32fe982db566f7be3617127853c598d01c1f42c1e86a3f76c827d43b`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 라이트·다크 모드 팝업 창 외형 및 앱 내 업데이트 설치는 미검증이다.

## 0.24.2 배포 결과

- [v0.24.2](https://github.com/tyt0815/Replica/releases/tag/v0.24.2)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `cb978b1`, 앱 버전은 `0.24.2+69`이다.
- `0.24.0`~`0.24.1`에서 추가한 음악 즉시 스트리밍·공용 `MediaCache`/`LocalMediaProxy` 경로를 제거하고 기존 다운로드 후 로컬 파일 재생 구조로 복원했다.
- [replica_theme.dart](../apps/replica/lib/theme/replica_theme.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart), [channel_page.dart](../apps/replica/lib/ui/channel_page.dart): 다크 테마 기본 `FilledButton`(다이얼로그 저장·확인·만들기 등) 배경을 `#27272A` + `#3F3F46` 테두리로 변경하고, 영상 재생목록 `'모두 재생'` 버튼과 채널 `'구독'` 버튼이 다크 모드에서 하얗게 보이던 문제를 수정했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.24.2.md` 종료 코드 0으로 포맷(60개 파일)·정적 분석·Flutter 테스트 99개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.24.2-release.apk`(27,796,011바이트)와 `Replica-0.24.2-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `34fff7fe984ffe2b21de070fddc3f69ded9cd13f775630a6a2d2975b11ee3962`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 다크 모드 버튼 외형 및 앱 내 업데이트 설치는 미검증이다.

## 0.24.1 배포 결과

- [v0.24.1](https://github.com/tyt0815/Replica/releases/tag/v0.24.1)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `8072d1086e9630dc4dc77a72adb63cf50f2d05ab`, 앱 버전은 `0.24.1+68`이다.
- [MainActivity.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt), [YMusicPlayerBridge.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/YMusicPlayerBridge.kt): `LocalMediaProxy(serveSabrHits = false)`로 오디오 전용 전환 시 캐시 히트 멈춤을 해결하고, `loadStream` 로드 직전 `stop()` 호출·`playWhenReady = true`·초기화/로드 12초 타임아웃·에러 시 자동 `resetStreamPlayer()` 복구·앱 시작 시 `warmUpStream()` 예열을 적용했다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.24.1.md` 종료 코드 0으로 포맷(61개 파일)·정적 분석·Flutter 테스트 101개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.24.1-release.apk`(27,867,183바이트)와 `Replica-0.24.1-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `7eb3e10daced4a5d0e777368ece9c216de929e171d58a48767124ef9d50af8eb`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 스트리밍+다운로드 병행 동작 및 앱 내 업데이트 설치는 미검증이다.

## 0.24.0 배포 결과

- [v0.24.0](https://github.com/tyt0815/Replica/releases/tag/v0.24.0)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `156b6b1ea0b473939889f63c9e6dcbf9e106200d`, 앱 버전은 `0.24.0+67`이다.
- [MainActivity.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt), [YMusicPlayerBridge.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/YMusicPlayerBridge.kt), [ReplicaBackend.kt](../apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ReplicaBackend.kt), [replica_audio_handler.dart](../apps/replica/lib/playback/replica_audio_handler.dart): `DiskMediaBlobCache`(128MB LRU)·`SqlDelightSegmentIndex` 기반 공용 `MediaCache`와 `LocalMediaProxy`를 구성해 영상/음악 `MsePlayer`와 `SabrSession` 다운로드(`cacheReadOnly = true`)가 세그먼트를 공유하도록 연결했다. 미다운로드 곡 선택 시 오디오 전용 `MsePlayer`로 즉시 스트리밍 재생을 시작하고 800ms 뒤 백그라운드에서 원본 음원을 저장하며, 스트리밍 실패 시 기존 다운로드 후 재생으로 자동 폴백한다.
- [streaming_playback_test.dart](../apps/replica/test/streaming_playback_test.dart): 즉시 스트리밍+백그라운드 다운로드 병행 및 스트리밍 실패 시 다운로드 폴백 회귀 테스트 2건을 추가했다.
- `./gradlew.bat :replica-backend:test` 종료 코드 0 및 `./scripts/release-android.ps1 -NotesFile docs/releases/0.24.0.md` 종료 코드 0으로 포맷(61개 파일)·정적 분석·Flutter 테스트 101개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.24.0-release.apk`(27,866,251바이트)와 `Replica-0.24.0-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `087682dffe5a5206ba2fafd710d9ec259ce0caa91acff4cc413cdf696803f2bf`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 스트리밍+다운로드 병행 체감 및 앱 내 업데이트 설치는 미검증이다.

## 0.23.3 배포 결과

- [v0.23.3](https://github.com/tyt0815/Replica/releases/tag/v0.23.3)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `ccce2e738bdb3ade110b610fea60e04c58162805`, 앱 버전은 `0.23.3+66`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.23.3.md` 종료 코드 0으로 포맷(60개 파일)·정적 분석·Flutter 테스트 99개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.23.3-release.apk`(27,795,863바이트)와 `Replica-0.23.3-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `9d7537206a774dce0dda23ac34066d57ca0c6c3e84b275fb6b9cd35338c9f804`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 다크 모드 외형 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.23.2 후속: 추천·일반 재생목록 세로 `...` 크기·색상 통일

- 아직 `0.23.3` 배포 전이며 `pubspec.yaml` 버전은 `0.23.2+65` 상태다.
- [music_discovery_shelf.dart](../apps/replica/lib/ui/music_discovery_shelf.dart): 추천 음악 재생목록 카드 세로 `...` 아이콘을 음악 재생목록 카드와 동일한 크기(`size: 22`, `36×36`, `left: 8`) 및 색상(`colorScheme.onSurface`)으로 맞췄다.
- [channel_page.dart](../apps/replica/lib/ui/channel_page.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 내 페이지·채널 일반 재생목록 카드의 `IconButton`에 `color: colorScheme.onSurface`를 지정해 다크 모드에서도 연하게 보이지 않도록 통일했다.
- 검증: `./scripts/check-android.ps1` 종료 코드 0으로 포맷(60개 파일, 0 변경)·정적 분석(이슈 없음)·Flutter 테스트 99개·Release 빌드(`dist/Replica-0.23.2-release.apk`, 26.5MB)·서명·패키지 검사를 통과했다.
- 미검증: 연결된 실기기가 없어 Fold8 실기기의 다크 모드 카드 외형은 미검증이다.

## 0.23.2 배포 결과

- [v0.23.2](https://github.com/tyt0815/Replica/releases/tag/v0.23.2)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `a038a45128d5c093ca70d2e196c5229e8c197b8b`, 앱 버전은 `0.23.2+65`이다.
- [replica_button_surface.dart](../apps/replica/lib/ui/replica_button_surface.dart), [replica_back_button.dart](../apps/replica/lib/ui/replica_back_button.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): `ReplicaButtonSurface`, `_DockCircleSurface`, `_FloatingDockCapsule`, `ReplicaBackButton`의 고정 흰색 배경을 제거해 다크 테마에서 `surfaceContainerHigh`와 `outline` 테두리를 적용했다. `_buildMiniPlayerCard`·`_buildPlaylistEditDock`의 `buildReplicaLightTheme()` 강제 호출을 `Theme.of(context)`로 교체하고 독 전경색·비활성 아이콘·활성 탭 알약 색상을 다크 테마에 맞췄다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.23.2.md` 종료 코드 0으로 포맷(60개 파일)·정적 분석·Flutter 테스트 99개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.23.2-release.apk`(27,795,791바이트)와 `Replica-0.23.2-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `874d781e17f38e67354c004dc75869b30c032631cff7de73e740f0ba831d7f84`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 다크 테마 전환 외형 및 앱 내 업데이트 설치는 미검증이다.

## 0.23.1 배포 결과

- [v0.23.1](https://github.com/tyt0815/Replica/releases/tag/v0.23.1)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `2031239803d251c9c2c8b235d03d61464b3869b9`, 앱 버전은 `0.23.1+64`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.23.1.md` 종료 코드 0으로 포맷(60개 파일)·정적 분석·Flutter 테스트 98개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.23.1-release.apk`(27,793,851바이트)와 `Replica-0.23.1-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `5aecceb3d5fdbac1ee89085f0ed164674e5f7cdf7dabdbbcd7706585caa19ef1`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 국가별 추천 음악 실시간 재생·재생목록 메뉴 동작 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.23.0 후속: 추천 음악 파싱 수정·재생목록 세로 메뉴·문구 통일

- 아직 `0.23.1` 배포 전이며 `pubspec.yaml` 버전은 `0.23.0+63` 상태다.
- [InnertubeSupplement.kt](../apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/InnertubeSupplement.kt), [InnertubeSupplementTest.kt](../apps/replica/android/replica-backend/src/test/kotlin/io/replicamedia/replica/backend/InnertubeSupplementTest.kt): 국가별 YouTube Music Hub(`UC-9-kyTW8ZkZNDHQJ6FgpwQ`) 응답이 빈 `sectionListRenderer`와 함께 실제 선반을 `richGridRenderer`(`richSectionRenderer` → `richShelfRenderer`)로 내려주고, 선반 다수가 `LOCKUP_CONTENT_TYPE_STATION` 타입이어서 빈 결과가 나오던 문제를 수정했다. `parseMusicHubResponse`에서 `richGridRenderer`와 `sectionListRenderer`를 모두 읽고 `LOCKUP_CONTENT_TYPE_STATION`을 재생목록으로 파싱하도록 보강했다.
- [music_discovery_shelf.dart](../apps/replica/lib/ui/music_discovery_shelf.dart), [channel_page.dart](../apps/replica/lib/ui/channel_page.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 음악 탭 추천 음악 재생목록 카드에 세로 `...`(`Icons.more_vert`) 버튼을 추가하고, 내 페이지·채널 재생목록 카드의 `...` 아이콘도 세로 점으로 통일했다. 기존 `'열기'`, `'YouTube에서 보기'` 항목을 제거하고 `'재생'`(영상 재생창)과 `'음악 재생'`(음악 플레이어) 2개만 제공하도록 변경했다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 음악 탭의 음악 재생목록 `...` 메뉴(카드·목록·상세)에 `'영상으로 재생'`을 추가했다. 음악 탭 소제목을 `'재생목록'`으로 정리하고 국가 선택 바 위에 `'추천 음악'` 소제목을 추가했으며, `'인기 음악'` 안내·오류 문구를 모두 `'추천 음악'`으로 통일했다.
- 검증: `./gradlew.bat :replica-backend:test` 종료 코드 0(신규 `InnertubeSupplementTest` 포함), `./scripts/check-android.ps1` 종료 코드 0으로 포맷(60개 파일, 0개 변경)·정적 분석(이슈 없음)·Flutter 테스트 98개·Release 빌드(`dist/Replica-0.23.0-release.apk`, 26.5MB)·서명·패키지 검사를 통과했다.
- 미검증: Fold8 실기기의 커버·내부 화면 세로·가로, 접기·펼치기 및 실기기에서의 국가별 추천 음악 실시간 재생·재생목록 메뉴 동작은 미검증이다.

## 0.23.0 배포 결과

- [v0.23.0](https://github.com/tyt0815/Replica/releases/tag/v0.23.0)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `3a5609194f89e52acc42e772f02cf3fda3690508`, 앱 버전은 `0.23.0+63`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.23.0.md` 종료 코드 0으로 포맷(60개 파일)·정적 분석·Flutter 테스트 98개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.23.0-release.apk`(27,794,431바이트)와 `Replica-0.23.0-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `9b7ab85d717e4691f4af8825eb0a0d18e924649736617a808d3966a4473ffc0f`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 회전·접기·펼치기, 실시간 YouTube Music Hub 국가별 추천 응답, UI 최적화 프레임 실측 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.23.0 음악 탭 국가별 추천·UI 렌더링/메모리 최적화

- 버전은 `0.23.0+63`이다.
- [InnertubeSupplement.kt](../apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/InnertubeSupplement.kt), [ReplicaBackend.kt](../apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ReplicaBackend.kt): 국가 코드 지정 시 `UC-9-kyTW8ZkZNDHQJ6FgpwQ` YouTube Music Hub를 해당 `gl`로 조회하는 `fetchMusicHub`를 추가하고, `popular_music` 요청의 `country` 파라미터 및 YouTube 지원 지역 목록을 반환하는 `music_regions` 요청을 연결했다.
- [music_feed.dart](../apps/replica/lib/models/music_feed.dart), [music_discovery_shelf.dart](../apps/replica/lib/ui/music_discovery_shelf.dart): 인기 음악 섹션의 가로 스크롤을 유지하면서 카드를 정사각형 음악 재생목록 형식에서 16:9 영상·영상 재생목록 형식(상단 겹침 바·우측 하단 `동영상 N개` 배지·재생 시간·시청 진행 바)으로 변경했다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): `'인기 음악'` 제목을 가로 국가 선택 바(`현재 위치` + 즐겨찾기한 국가 칩 + 끝부분 별표 아이콘)로 교체했다. 별표 아이콘을 누르면 즐겨찾기 국가 설정 다이얼로그가 열리며 즐겨찾기한 국가가 항상 최상단에 고정 표시되고 `app_settings.json`에 저장된다. 국가 칩 선택 시 해당 국가 추천 음악을 불러오며, 재생목록 탭 시 영상 재생목록 상세 화면을, 곡 탭 시 영상 재생창(`VideoWatchPane`)을 연다.
- UI 최적화 10종 적용:
  - [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 분할 화면 전환(`_splitMediaController`) 중 매 프레임 `_buildMediaDock` 재생성 제거, 분할 화면·PiP/음악 독 좌우 스왑을 `Positioned(left)`에서 `Transform.translate`로 전환, 다운로드 중인 곡 행의 `ValueListenableBuilder`를 진행률 문구·인디케이터로 축소, 내 페이지 계정 재생목록을 `CustomScrollView` + `SliverList.builder`로 가상화, 잔존 `MediaQuery.of`를 속성별 API로 교체, 홈 Shorts·시청 기록·독/계정 아바타에 디코딩 크기 제한 적용.
  - [video_feed_card.dart](../apps/replica/lib/ui/video_feed_card.dart), [video_network_image.dart](../apps/replica/lib/ui/video_network_image.dart): `VideoWatchedProgressBar`를 자기 `track.id` 변경 시에만 리빌드되도록 분리하고, `VideoFeedCard`의 정규식을 정적 상수로 추출했다. `VideoNetworkImage`에 고정 폭 `LayoutBuilder` 생략과 `gaplessPlayback: true`를 적용했다.
  - [now_playing_sheet.dart](../apps/replica/lib/ui/now_playing_sheet.dart), [music_discovery_shelf.dart](../apps/replica/lib/ui/music_discovery_shelf.dart), [account_playlist_card.dart](../apps/replica/lib/ui/account_playlist_card.dart), [video_comments_panel.dart](../apps/replica/lib/ui/video_comments_panel.dart), [video_description_panel.dart](../apps/replica/lib/ui/video_description_panel.dart), [channel_post_images.dart](../apps/replica/lib/ui/channel_post_images.dart): 잔존 `MediaQuery.of`를 속성별 API로 교체하고 카드·아바타·커뮤니티 이미지에 `decodeHeight`/`cacheWidth`/`cacheHeight` 및 `gaplessPlayback`을 적용했다.
  - [ui_optimization_test.dart](../apps/replica/test/ui_optimization_test.dart): `VideoWatchedProgressBar`의 타 ID 무리빌드와 `VideoNetworkImage` 고정 폭 `LayoutBuilder` 생략 회귀 테스트 2건을 추가했다.
- 검증: `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷(60개 파일, 0개 변경)·정적 분석(이슈 없음)·Flutter 테스트 98개·Release 빌드(`dist/Replica-0.23.0-release.apk`, 26.5MB)·서명·패키지·버전 검사를 통과했다.
- 미검증: 실기기(Fold8 커버·내부 화면 세로·가로, 회전·접기·펼치기) 및 에뮬레이터에서 실제 YouTube Music Hub 국가별 실시간 응답·영상 재생목록 상세·영상 재생·UI 최적화 프레임 실측은 미진행이다.

## 0.22.6 배포 결과

- [v0.22.6](https://github.com/tyt0815/Replica/releases/tag/v0.22.6)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `55d09feec36c15f734067fd479249f27a9d41efa`, 앱 버전은 `0.22.6+62`다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.22.6.md` 종료 코드 0으로 포맷·정적 분석·Flutter 테스트 96개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.22.6-release.apk`(27,750,871바이트)와 `Replica-0.22.6-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `84445944f39a3bafe9cb23dc393172ccaf9601ae4a7d2d827c338542b0e44864`로 일치했다.
- 미검증 항목: Fold8 실기기의 하드웨어 GPU 기준 커버·내부 화면 세로·가로, 접기·펼치기, 외부 PiP·전체화면 전환 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.22.6 영상 재생 렉 최적화 (루트 리빌드·네이티브 틱·순수 Texture 전환)

- 버전은 `0.22.6+62`이다. GitHub Release 게시는 미진행이다.
- [video_feed_card.dart](../apps/replica/lib/ui/video_feed_card.dart), [video_playlist_panel.dart](../apps/replica/lib/ui/video_playlist_panel.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 영상 시청 진행률(`_videoWatchedPercents`)을 `ValueNotifier`와 `VideoWatchedProgressBar`로 분리해 재생 중 진행률이 1% 바뀔 때마다 앱 최상위 `_ReplicaMusicAppState`와 전체 `VideoAppearance` 하위 위젯이 리빌드되던 문제를 제거했다.
- [InlineVideoView.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt): `msePlayer.progress.collect`가 매 틱마다 `playerState()` 전체 맵과 화질·자막 리스트를 재생성하던 경로를 스칼라 5개 필드만 비교·전송하는 `emitProgress()`로 분리했다.
- [InlineVideoView.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt), [MainActivity.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt), [video_watch_layout.dart](../apps/replica/lib/ui/video_watch_layout.dart): 빈 `FrameLayout`을 올리던 `AndroidView`(PlatformView)를 제거하고 `InlineVideoHost`(`MethodChannel`) + 순수 Flutter `Texture` 단일 레이어로 전환했다. `keepScreenOn`은 `WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON`, 뷰포트 크기는 Flutter `LayoutBuilder`에서 전달한다.
- 에뮬레이터 검증 (`webtube_pixel`, Android 15 x86_64, `swiftshader_indirect`): `10 second piano` 검색 → 영상 재생 → 6회 스크롤 → 자동 다음 영상 → PiP 축소 전환을 확인했다. `AndroidView` 유지 기준선 대비 최대 프레임 스파이크가 `204.22ms → 94.35ms`로 감소했으며, 재생·PiP·시청 진행 바 실시간 갱신 모두 런타임 예외 없이 동작했다.
- 미검증: Fold8 실기기의 하드웨어 GPU 기준 커버·내부 화면 세로·가로, 접기·펼치기, 외부 PiP 및 전체화면 전환.

## 0.22.5 배포 결과

- [v0.22.5](https://github.com/tyt0815/Replica/releases/tag/v0.22.5)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `0949970e29579f9681ca42abda04656e5e25d58e`, 앱 버전은 `0.22.5+61`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.22.5.md` 종료 코드 0으로 포맷·정적 분석·Flutter 테스트 96개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.22.5-release.apk`(27,807,859바이트)와 `Replica-0.22.5-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `326211b5fab23005525eb10ca9fbb12531ab2f0b6fbe7cad89603dcdeec70c97`로 일치했다.
- 미검증 항목: Fold8 실기기의 커버·내부 화면 세로·가로, 실제 접기·펼치기, 실계정 대규모 재생목록, 실기기 Profile 수치 비교 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.22.5 다운로드·저장소 구조 정리와 쇼츠 재생 경로 통합

- 버전은 `0.22.5+61`이다. GitHub Release 게시 없이 Release APK를 생성했다. `vendor/YMusicV4`의 고정 커밋과 재생·서명 해독·SABR·FFmpeg 구현은 유지했다.
- [download_scheduler.dart](../apps/replica/lib/playback/download_scheduler.dart): 앱 전체의 최대 동시 작업을 3개, 백그라운드 작업을 2개로 제한한다. 현재 재생·다음 곡 준비·수동·자동 다운로드 순으로 처리한다. 대기 중 작업의 승격을 실제로 수행하며 취소한 작업과 같은 ID의 새 작업을 구분한다. FFmpeg 슬롯은 네이티브에서 1개로 제한하고 썸네일 네트워크 대기는 변환 슬롯 밖에서 처리한다.
- [backend_request_scope.dart](../apps/replica/lib/core/backend_request_scope.dart), [MainActivity.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt): 일반 요청과 다운로드에 요청 ID 기반 취소를 연결했다. 검색·채널 전환·영상 세션 해제·재생목록 재조회 시 이전 요청을 취소한다. 결과 응답은 한 번만 전송하고, Dart에서는 취소된 결과가 보관함을 변경하지 않도록 검사한다. 비어 있던 코어의 다운로드 승격 API와 이전 영상 ID 기반 취소 API를 제거했다. 취소·실패 시 해당 다운로드의 `.part`·`.mux`를 정리한다.
- [library_repository.dart](../apps/replica/lib/playback/library_repository.dart), [DownloadCatalog.kt](../apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/DownloadCatalog.kt): 다운로드 상태·개수·총용량을 단일 저장소에서 관리하고 목록 스냅샷은 필요할 때 생성한다. 다운로드 완료 때마다 비활성 피드·재생목록을 전부 다시 병합하지 않는다. 동시에 진행된 이전 재조회가 새 다운로드를 덮어쓰지 않도록 리비전으로 병합한다. 네이티브 카탈로그는 기존 `.meta/*.json`을 유지하고 변경된 파일만 다시 파싱한다. 새로고침과 앱 복귀 시 외부 파일 변경을 반영한다. Dart의 동기 파일 검사 대신 실제 파일 확보 시 비동기로 확인한다.
- [storage_cleanup_service.dart](../apps/replica/lib/playback/storage_cleanup_service.dart): UI에서 저장소 정리 정책과 실행을 분리했다. 파일 정보를 비동기로 읽고, 현재 재생곡을 제외하며 최대 50개씩 배치 삭제한다. 실제 삭제 성공 ID만 인덱스에서 제거한다.
- [ThumbnailStore.kt](../apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ThumbnailStore.kt), [thumbnail_cache.dart](../apps/replica/lib/core/thumbnail_cache.dart): 썸네일 파일 소유권과 60MB·400개 정리를 네이티브로 통합했다. Dart는 같은 파일을 직접 사용하며 다시 복사하지 않는다. 이전 `thumbs` 중복 캐시만 정리한다. 원본 음원과 `.meta`의 곡 정보는 이 캐시 정리에서 삭제하지 않는다. 메모리 인덱스가 가리키던 파일이 정리된 경우 재요청한다. 고해상도 미지원 안내 이미지처럼 1,500바이트 미만 응답은 저장하지 않아 다음 후보가 같은 키에서 막히지 않도록 했다.
- [playback_persistence.dart](../apps/replica/lib/playback/playback_persistence.dart), [json_storage.dart](../apps/replica/lib/core/json_storage.dart): 연속 위치 이벤트가 저장을 계속 미루던 debounce를 주기 저장으로 바꿨다. 약 1.2초마다 최신 위치를 저장하고 백그라운드 진입 시에도 저장한다. 대기열 전체는 바뀔 때 저장하고 위치·인덱스는 작은 별도 파일에 기록한다. 서로 다른 파일의 쓰기는 분리하고 같은 파일의 쓰기·삭제 순서는 보존한다. JSON 인코딩 실패 후 다음 저장도 진행된다.
- [playlist_repository.dart](../apps/replica/lib/playback/playlist_repository.dart), [RequestCache.kt](../apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/RequestCache.kt): 재생목록 첫 페이지부터 표시하고 다음 페이지를 이어 받는다. 원격 편집·동기화 검증의 전체 조회는 유지한다. 채널 정보는 계정별 요청을 공유하고 최대 256개·5분 동안 보관하며 구독 변경 시 무효화한다. 채널 아바타 캐시도 제한한다. 숨겨진 탭의 ticker는 중단한다.
- [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 홈·채널 쇼츠를 포함한 모든 영상 진입점 이름을 `_openVideo`로 정리했다. 현재 쇼츠 전용 플레이어는 없으며 일반 `VideoWatchPane`·`VideoPlayerViewport`·`InlineVideoSurface`를 사용한다. 쇼츠 선택 → 네 가지 배치 → 전체화면 → 일반 영상 전환에서 같은 재생창과 표면을 사용하는 회귀 테스트를 추가했다.
- 데이터 호환성: 기존 설정·보관함·`.meta`·`playback_state.json`은 그대로 읽는다. `playback_state.json`에 `queue_revision`을 추가하고 `playback_position.json`을 함께 사용한다. 리비전이 다른 위치 파일은 적용하지 않는다. 이전 버전으로 내리면 별도 위치 파일을 무시해 마지막 대기열 저장 당시 위치로 복원될 수 있다. 재설치·데이터 초기화는 필요하지 않다.
- 검증: `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷·정적 분석·Flutter 테스트 96개·Release 빌드·서명·패키지·버전 검증을 통과했다. Android 디렉터리의 `./gradlew.bat :replica-backend:test` 종료 코드 0이며 Kotlin 테스트 9개가 통과했다. Gradle/Kotlin 향후 지원 버전 경고는 기존 상태로 남아 있다.
- Android 15 x86_64 에뮬레이터에서 기존 `0.22.4+60` 위에 업데이트 설치했다. `10 second piano` 검색 후 저장소 권한 안내 → 음악 다운로드·변환 → 48kHz 출력(`state:started`) → 일시정지(`state:paused`)를 확인했다. 실제로 3곡이 저장됐고 `.meta`에 완료 JSON 3개가 있으며 관찰 시점에 `.part`가 남지 않았다. 영상 스트리밍의 분할 화면 출력도 확인했다. 강제 종료·재실행 후 음악 대기열과 보관함 `3곡 · 00:30:45` 복원을 확인했다. 확인한 Flutter/Android 로그에 런타임 예외는 없었다.
- 산출물: `dist/Replica-0.22.5-release.apk`(27,807,859바이트)와 `.sha256`. 최종 APK의 SHA-256은 `326211b5fab23005525eb10ca9fbb12531ab2f0b6fbe7cad89603dcdeec70c97`이다. 최종 APK도 업데이트 설치·실행·런타임 오류 부재를 다시 확인했다.
- 미검증: Fold8 실기기의 커버·내부 화면 세로·가로, 실제 접기·펼치기, 실계정 대규모 재생목록, 실기기 Profile 빌드의 프레임 시간·메모리·다운로드 대기 시간 전후 비교. 쇼츠 공통 UI는 위젯 테스트로 확인했으며 실제 Shorts 영상의 실기기 재생은 남아 있다. 다음 시작점은 실기기에서 음악 일괄 다운로드 중 재생 요청과 취소·재요청을 재현하고 수치를 비교하는 것이다.
- 미구현: SQLite 영속 DB 전환은 기존 파일 호환성을 유지하는 증분 카탈로그로 대체했다. 엔진 예열 정책과 진행률 폴링을 이벤트 방식으로 바꾸는 작업은 실기기 측정 없이 첫 재생 지연·전력 사용을 단정할 수 없어 이번 변경에서 제외했다. 실행 중 네이티브 변환을 선점하지 않으며 작업 경계에서 취소와 결과 반영을 처리한다. GitHub Release는 게시하지 않았다.

## 0.22.4 배포 결과

- [v0.22.4](https://github.com/tyt0815/Replica/releases/tag/v0.22.4)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `3ab65338af5b6e72d629def36d755f40b07650c7`, 앱 버전은 `0.22.4+60`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.22.4.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 83개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.22.4-release.apk`(27,782,171바이트)와 `Replica-0.22.4-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `feae4d6ec1c05fed3d2b23a31d3ebd9c127316b8dd612428729b12d3dd8ad7dd`로 일치했다.
- 추가 구현 요약:
  - [video_watch_session.dart](../apps/replica/lib/ui/video_watch_session.dart), [video_feed_card.dart](../apps/replica/lib/ui/video_feed_card.dart), [video_playlist_panel.dart](../apps/replica/lib/ui/video_playlist_panel.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 영상 시청 위치를 로컬(`video_watch_progress.json`, 최대 500개)에 저장하고 `VideoAppearance.watchedPercents`를 통해 기록·홈 피드·검색·구독·채널·재생목록·내 페이지 모든 영상 썸네일 하단에 빨간 진행 바를 표시했다. 재실행 시 마지막 시청 위치(또는 서버 `watchedPercent`)부터 자동 이어보기를 지원한다.
  - [video_watch_layout.dart](../apps/replica/lib/ui/video_watch_layout.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 영상창 플레이어 영역을 기존 16:9 고정 비율로 되돌리고 고급 설정의 하단 상세 최소 높이 항목을 제거했다(키보드 표시 시 영상 크기 고정 유지).
  - [MainActivity.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 가로가 긴 영상(`aspect > 1.0`)만 가로모드로 회전하고 세로가 긴 영상(`aspect <= 1.0`)은 회전 없이 현재 방향을 유지한 채 전체화면으로 전환한다.
  - [cancelable_refresh_indicator.dart](../apps/replica/lib/ui/cancelable_refresh_indicator.dart), [channel_page.dart](../apps/replica/lib/ui/channel_page.dart), [replica_music_app.dart](../apps/replica/lib/ui/replica_music_app.dart): 당겨서 새로고침 도중 손을 떼기 전에 위로 다시 올리면 새로고침이 취소되도록 전 화면에 적용했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 실기기 이어보기·세로 영상 전체화면 무회전·당겨서 새로고침 취소 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.22.4 UI 공통화·성능 최적화

- 버전은 `0.22.4+60`이다. 배포 게시 없이 Release APK를 생성했다. 기존 저장 데이터 형식은 유지하며 데이터 초기화는 필요하지 않다.
- [media_workspace.dart](../apps/replica/lib/ui/media_workspace.dart): 단일·분할·넓은 가로 화면의 독 조립을 `MediaWorkspaceDock`으로 통합했다. 음악·영상 재생창은 `PlaybackPresentation`의 같은 닫기 정책을 사용한다. `RetainedTabView`는 탭을 처음 방문할 때 생성하고, 비활성 탭의 위젯을 보존한 뒤 재선택 시 최신 데이터를 반영한다. PiP 핀치는 전용 컨트롤러를 통해 독만 갱신하며, 제스처 종료 시 목록 하단 여백을 반영한다.
- [video_watch_session.dart](../apps/replica/lib/ui/video_watch_session.dart), [video_player_controls.dart](../apps/replica/lib/ui/video_player_controls.dart), [InlineVideoView.kt](../apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt): 진행 알림과 컨트롤 알림을 분리했다. Android는 변경된 상태만 전송하고 Dart는 이를 병합한다. 위치 변경 시 화질·자막 목록과 전체 컨트롤을 다시 만들지 않고 진행 표시만 갱신한다.
- [json_storage.dart](../apps/replica/lib/core/json_storage.dart): 설정·보관함·재생 대기열의 비동기 파일 읽기와 직렬 저장·삭제를 통합했다. 큰 JSON 인코딩과 64KiB 이상 문자열 디코딩은 isolate로 분리했다. 비동기 복원 완료 전에 사용자 재생·세션 변경·해제가 발생하면 이전 상태가 현재 상태를 덮어쓰지 않도록 보호했다. 테스트에는 저장소를 주입해 실제 파일 I/O와 UI 동작을 구분한다.
- [thumbnail_cache.dart](../apps/replica/lib/core/thumbnail_cache.dart), [now_playing_sheet.dart](../apps/replica/lib/ui/now_playing_sheet.dart), [video_network_image.dart](../apps/replica/lib/ui/video_network_image.dart): 커버의 동기 디스크 조회 API와 불필요한 디스크 인덱스를 제거했다. 음악·재생목록 색상 추출을 통합하고 음악의 하단 색상 가중치를 유지했다. 색상 캐시는 최대 256개로 제한하고 동일 커버의 중복 추출을 합친다. 영상·Shorts·채널 이미지는 표시 폭과 화면 배율에 맞춰 디코딩하며 크기를 단계화한다.
- [download_index.dart](../apps/replica/lib/playback/download_index.dart): 다운로드 상태 병합을 통합하고 변경 없는 곡·목록 객체를 재사용한다. 검색·홈뿐 아니라 구독·시청 기록·계정 및 음악 재생목록·탭 스택의 재생목록에도 같은 갱신 경로를 적용한다. 앱 테마도 재사용한다.
- 검증: `./scripts/check-android.ps1` 종료 코드 0. 의존성 복원·포맷 검사·정적 분석·테스트 81개·Release 빌드·배포 서명·패키지 ID·버전 검증을 통과했다. 초기 빌드의 MinGW 경로 누락을 기존 도구 경로 지정으로 해결했다. Gradle/Kotlin의 향후 지원 버전 경고는 남아 있으며 이번 UI 변경에서 도구 버전을 올리지는 않았다.
- 산출물: `dist/Replica-0.22.4-release.apk`와 `.sha256`. SHA-256은 `8df6dc11fbb6643f166de637f75b47f4caa01b992889ee16d0851a6c0d294aa7`이다.
- Android 15 x86_64 에뮬레이터의 기존 `0.20.1+42` 위에 Release `0.22.4+60` 업데이트 설치를 확인했다. 검색 `10 second piano`의 결과 선택 후 YMusic 영상과 48kHz 오디오 출력(`state:started`)을 확인했다. `360×840`, `840×360`, `710×840`, `840×710`에서 화면 전환 후 영상 출력과 검색어 유지, 분할 화면 동시 표시를 스크린샷으로 확인했다. 단일 화면 복귀·PiP 유지·일시정지 후 `state:paused`·PiP 닫기를 확인했다. 확인한 Flutter/Android 로그에 런타임 예외는 없었다. 재생 중 UI Automator가 idle 상태를 얻지 못한 경우에는 이전 XML을 검증 근거로 사용하지 않고 크기 변경 완료 후 스크린샷으로 대체했다.
- 미검증: Fold8 실기기의 커버·내부 화면과 실제 접기·펼치기, Profile 빌드의 UI/raster 프레임 시간·GPU 사용량·메모리 개선 폭, 실기기 앱 내 업데이트 설치. 다음 시작점은 같은 재생·PiP·댓글 흐름의 실기기 Profile 전후 비교다.
- 미구현: 영상 `AndroidView`/`Texture` 수명주기 교체는 진행하지 않았다. 기존 GPU 가속 경로를 유지하며, 이 교체는 PiP·회전·접기·재생 세션의 별도 검증이 필요하다. GitHub Release 게시도 요청 범위에 포함하지 않았다.

## 0.22.3 배포 결과

- [v0.22.3](https://github.com/tyt0815/Replica/releases/tag/v0.22.3)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `2c623172b16c56d0aad753f2f885dce32631471d`, 앱 버전은 `0.22.3+59`다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.22.3.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 67개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.22.3-release.apk`(27,780,255바이트)와 `Replica-0.22.3-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `2f3bdef4ce2982cca9c91d2352c48861cca5a429e688122bb88560989ea1091a`로 일치했다.
- 구현 요약:
  - [InnertubeSupplement.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/InnertubeSupplement.kt): 홈 피드 `videoRenderer`의 `thumbnailOverlayTimeStatusRenderer.text`와 `lockupViewModel`의 `contentImage` 하위 `thumbnailBadgeViewModel`·`thumbnailOverlayProgressBarViewModel`까지 추출해 라이브가 아닌 홈 영상 썸네일 우하단에 총 재생시간을 표시하도록 보강했다.
  - [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 재생창 열기/닫기 시 음악 독과 인앱 PiP가 아래로 내려가고 복귀하는 애니메이션(`_animateMediaDock`)을 복구하고, `paired-media-dock`에 `Clip.none`과 하단 내비게이션 바 아래까지의 이동 거리를 적용해 화면 맨 밑까지 자연스럽게 사라지도록 수정했다. 음악 독·PiP 위로 스와이프 열기 제스처를 제거해 탭으로만 재생창이 열리도록 변경했다.
  - [video_watch_layout.dart](apps/replica/lib/ui/video_watch_layout.dart), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 키보드 여백(`viewInsets.bottom`)을 하단 상세·패널 영역에만 적용해 단일·분할 화면 모두 키보드 표시 시 영상 크기가 줄어들지 않게 했다. 영상창 높이를 영상 실제 종횡비(`videoSurface`)에 맞춰 좌우 꽉 차게 조정하고 하단 상세 최소 높이(기본 `30dp`)를 `설정 → 고급 → 영상창 하단 상세 최소 높이`에서 변경·저장할 수 있게 했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 실계정 홈 영상 재생시간 배지, 키보드 표시 중 영상 크기 고정, 동적 종횡비 및 앱 내 업데이트 설치는 미검증이다.

## 0.22.2 배포 결과

- [v0.22.2](https://github.com/tyt0815/Replica/releases/tag/v0.22.2)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `0ada884ac137870c88a3632465d0e2e98bc17313`, 앱 버전은 `0.22.2+58`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.22.2.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 67개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.22.2-release.apk`(27,784,687바이트)와 `Replica-0.22.2-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `1da5af13ce0cf56ba22d710c9533d0ed4e54bc7fe36f50dc626c6e79b17715dc`로 일치했다.
- 구현 요약:
  - [InnertubeSupplement.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/InnertubeSupplement.kt), [ReplicaBackend.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ReplicaBackend.kt): 홈 피드(`FEwhat_to_watch`)에서 일반 영상·Shorts 선반(`shorts_shelves`)·피드백 토큰(`not_interested_token`, `dont_recommend_channel_token`)을 단일 요청으로 파싱하고, 실패 시 `vendor/YMusicV4` 홈 피드로 자동 폴백하도록 구현했다. `video_feedback` 액션(`youtubei/v1/feedback`)도 추가했다.
  - [library_models.dart](apps/replica/lib/models/library_models.dart), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 홈 피드에 Shorts 가로 스크롤 9:16 카드 선반을 배치하고, 영상 더보기(`...`) 메뉴에 `관심 없음`·`채널 관심 없음`을 추가해 즉시 숨김 및 피드백 API 전송을 연결했다.
  - [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): `_TabStackEntry`(`_ChannelStackEntry`, `_PlaylistStackEntry`)로 채널에서 재생목록을 열 때 내 페이지로 이동하지 않고 현재 탭 스택 위에 쌓도록 수정했다.
  - [account_playlist_card.dart](apps/replica/lib/ui/account_playlist_card.dart), [channel_page.dart](apps/replica/lib/ui/channel_page.dart): 채널 재생목록 카드를 상단 적층 바·16:9 썸네일·우하단 `동영상 N개` 배지·상단 정렬 텍스트·우측 `...` 메뉴로 개편했다.
  - [video_playlist_panel.dart](apps/replica/lib/ui/video_playlist_panel.dart): `VideoPlaylistTrackRow` 메타데이터를 `formatVideoMetadata(..., viewsPrefix: '▷')`로 통일해 `조회수 n` 대신 `▷` 아이콘 접두사를 표시한다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 실계정 홈 Shorts 선반·피드백 API 실응답 및 앱 내 업데이트 설치는 미검증이다.

## 0.22.1 배포 결과

- [v0.22.1](https://github.com/tyt0815/Replica/releases/tag/v0.22.1)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `e500806328d89392c395c359b69f010246b8ccc2`, 앱 버전은 `0.22.1+57`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.22.1.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 66개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.22.1-release.apk`(27,738,559바이트)와 `Replica-0.22.1-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `b02a902ccef3a393a7804459d29379dbaaf5d3dce5e88abbe1ac11dee7de98ba`로 일치했다.
- 구현 요약:
  - [channel_page.dart](apps/replica/lib/ui/channel_page.dart): 채널 Shorts 탭을 3열(넓은 화면 4~5열) 9:16 세로 썸네일 그리드(`SliverGrid`)로 표시하고 우상단 더보기(`...`) 버튼과 좌하단 조회수 오버레이를 추가했다. 일반 채널 영상 카드에도 더보기(`...`) 메뉴를 연결했다.
  - [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 영상 항목 더보기 메뉴 첫 항목을 `음악 재생`으로, 음악 항목 더보기 메뉴 첫 항목을 `영상 재생`으로 전환했다.
  - [v015_features_test.dart](apps/replica/test/v015_features_test.dart), [widget_test.dart](apps/replica/test/widget_test.dart): 채널 Shorts 3열 그리드·조회수·더보기 메뉴 테스트와 영상·음악 항목 더보기 메뉴 라벨 검사를 추가·갱신했다.
- 미구현 항목: 홈 화면 Shorts 섹션은 `vendor/YMusicV4`의 `extractHomeFeed`가 `reelShelfRenderer`·`shortsLockupViewModel`을 건너뛰어 구현하지 않았다. 영상 메뉴의 `관심 없음`·`채널 관심 없음`은 `vendor/YMusicV4` 및 프로젝트 내 YouTube `feedback` API 구현이 없어 제외했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 채널 Shorts 그리드 외형 및 앱 내 업데이트 설치는 미검증이다.

## 0.22.0 배포 결과

- [v0.22.0](https://github.com/tyt0815/Replica/releases/tag/v0.22.0)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `751e4fc9dc446b8e81a610cc7aa9c879086aca16`, 앱 버전은 `0.22.0+56`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.22.0.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 65개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.22.0-release.apk`(27,723,239바이트)와 `Replica-0.22.0-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `939085f58f8b12406d6f05ca2a9888b77beaf61ac01cd144c02d0df2e2989b8a`로 일치했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 세로/가로 영상 전체화면 방향 전환, 재생목록 히어로 팔레트 및 재생목록 독·패널 동작, 앱 내 업데이트 설치는 미검증이다. 다음 시작점은 실기기 업데이트 설치 후 신규 UI·재생목록 독·방향별 전체화면 확인이다.

## Android 0.22.0 설정 세부창 아이콘 제거·영상 재생목록 UI/독/패널·방향별 전체화면

- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): `_buildSettingsNavigationRow`의 기본 `Icons.tune_rounded`를 제거해 설정 메인 화면에만 아이콘을 표시하고, 앱 정보·디스플레이·품질·저장소 관리·고급 세부 화면의 항목 아이콘을 제거했다.
- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart), [video_playlist_panel.dart](apps/replica/lib/ui/video_playlist_panel.dart): 영상 재생목록 상세(`_buildAccountPlaylistPage`)를 썸네일 메인 컬러 추출(`_resolvePlaylistHeroPalette`) 그라데이션 히어로 + 좌우 꽉 찬 16:9 썸네일 + `모두 재생`/공유 버튼 + 16:9 가로 썸네일 영상 목록(`VideoPlaylistTrackRow`)으로 개편했다.
- [video_watch_models.dart](apps/replica/lib/models/video_watch_models.dart), [video_playlist_panel.dart](apps/replica/lib/ui/video_playlist_panel.dart), [video_watch_layout.dart](apps/replica/lib/ui/video_watch_layout.dart), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 재생목록 영상을 실행할 때 일반 영상 재생창 하단에 반투명 재생목록 독(`VideoPlaylistDockBar`)을 배치하고, 탭하면 댓글창과 같은 실시간 슬라이드 패널(`VideoWatchPanel.playlist`, `VideoPlaylistPanel`)로 열리도록 구현했다. 반복·셔플 및 영상 종료 시 재생목록 다음 영상 자동 이동을 지원한다.
- [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt), [platform_adapters.dart](apps/replica/lib/core/platform_adapters.dart), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 영상 전체화면 진입 시 영상 종횡비(`videoSurface.value.$2 < 1.0`)가 세로로 길면 `SCREEN_ORIENTATION_SENSOR_PORTRAIT`, 가로로 길면 `SCREEN_ORIENTATION_SENSOR_LANDSCAPE`로 전환하도록 수정했다.
- [video_comments_panel_test.dart](apps/replica/test/video_comments_panel_test.dart): `VideoWatchPanel.playlist` 헤더 드래그 스크롤 유지 테스트를 포함해 전체 65개 테스트가 통과했다.
- 버전은 `0.22.0+56`이다. `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷·정적 분석·위젯 테스트 65개·서명과 패키지·버전 검사·Release 빌드를 통과했다. 산출물은 `dist/Replica-0.22.0-release.apk`(27,723,239바이트, SHA-256 `939085f58f8b12406d6f05ca2a9888b77beaf61ac01cd144c02d0df2e2989b8a`)와 해당 `.sha256`이다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 세로/가로 영상 전체화면 방향 전환, 재생목록 히어로 팔레트 및 재생목록 독·패널 실기기 동작은 미검증이다. GitHub Release 게시는 미진행이다.

## 0.21.2 배포 결과

- [v0.21.2](https://github.com/tyt0815/Replica/releases/tag/v0.21.2)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `aadb3492b1bdd1050497cbc8eab9bad03d5ceff9`, 앱 버전은 `0.21.2+55`다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.21.2.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 64개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.21.2-release.apk`(27,704,375바이트)와 `Replica-0.21.2-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `e3ada3b659358f4b9a504c33d3f7ca8a38f36cfd909811df533b3b09659863c6`으로 일치했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 외부 PiP 닫기 오디오 중단, PiP 핀치·아래 스와이프 닫기 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.21.2 외부 PiP 종료 일시정지·댓글 트리/헤더·PiP 제스처·Shorts 뷰어 제거

- 외부 PiP를 닫을 때 `Activity.onStop()` 시점에는 아직 `onPictureInPictureModeChanged(false)`가 호출되기 전이라 `_inSystemPip == true` 상태로 일시정지가 건너뛰어지던 문제를 수정했다. [VideoPlayerStore.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/VideoPlayerStore.kt)의 `pauseActive()`를 [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt)의 `onStop()`에서 호출하고, [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart)의 `pipModeStream` 종료 시에도 백그라운드 상태면 일시정지한다.
- [video_comments_panel.dart](apps/replica/lib/ui/video_comments_panel.dart): 댓글 트리 선 색상을 반투명 대신 불투명 회색(`Color.alphaBlend`)으로 변경하고 `StrokeCap.butt`를 적용해 분기점 색상 겹침을 제거했다. 헤더의 인포 아이콘을 제거하고 인기순·최신순 정렬 버튼을 닫기(`X`) 버튼 왼쪽으로 이동했다.
- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): PiP만 있을 때 좌우 이동을 제거하고 우하단에 고정했다. `_VideoPictureInPictureState`에서 핀치 발생 시 다음 단일 터치 전까지 다른 제스처를 모두 차단해 핀치 중 PiP가 꺼지는 문제를 수정했다. PiP·음악 독 아래로 내려 끄기에 실시간 슬라이드 애니메이션(`_pipDismissController`, `_musicDismissController`)을 적용했고, 재생창 열기/닫기 시 독이 이동하지 않고 제자리에 고정되도록 변경했다.
- `ShortsExperimentActivity.kt`와 관련 Manifest·채널·어댑터·`onSelectShort` 분기를 제거해 채널 Shorts 탭에서도 일반 영상 스트리밍으로 바로 재생하도록 정리했다.
- 버전은 `0.21.2+55`이며 [릴리스 노트](releases/0.21.2.md)를 작성했다. `./scripts/check-android.ps1` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 64개·서명과 패키지·버전 검사·Release 빌드를 통과했다.

## 0.21.1 배포 결과

- [v0.21.1](https://github.com/tyt0815/Replica/releases/tag/v0.21.1)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `2d0e86c0e6531eb06a7a3a345e3f902a6c3dc29e`, 앱 버전은 `0.21.1+54`다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.21.1.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 64개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.21.1-release.apk`(27,764,555바이트)와 `Replica-0.21.1-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `e359023c066ca03970b70ccf11cfb1cdc99d322c7cf841d01be419a9339ac274`로 일치했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 다이얼로그 표시 중 외부 PiP 진입, 인앱 PiP 핀치 시 음악 독 고정 및 앱 내 업데이트 설치는 미검증이다.

## Android 0.21.1 외부 PiP 다이얼로그 차단·인앱 PiP 최소 기본 크기·음악 독 고정

- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart):
  - `MaterialApp.builder` 최상단에 `_inSystemPip && _video != null` 조건의 `system-pip-video-overlay`(`InlineVideoMirror` + 검정 배경)를 추가해 다이얼로그·팝업 등 루트 `Navigator` 오버레이가 떠 있어도 외부 PiP에는 영상만 표시되도록 수정했다.
  - 인앱 PiP 기본 폭을 `limits.max`에서 `limits.min`(최소 크기)으로 변경했다.
  - PiP와 음악 독 공존 시(`compact: true`) 음악 독 폭을 PiP 크기와 무관하게 `_musicDockMinWidth`로 고정하고 제목·아티스트 영역을 제거했다.
- [widget_test.dart](apps/replica/test/widget_test.dart): PiP 단독 기본 폭(`168dp`) 및 PiP 공존 음악 독의 고정 폭(`186dp`)과 제목·아티스트 미표시 검사를 갱신·추가했다.
- 버전은 `0.21.1+54`다. `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷·정적 분석·위젯 테스트 64개·서명과 패키지·버전 검사·Release 빌드를 통과했다. 산출물은 `dist/Replica-0.21.1-release.apk`(27,764,555바이트, SHA-256 `e359023c066ca03970b70ccf11cfb1cdc99d322c7cf841d01be419a9339ac274`)와 해당 `.sha256`이다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 다이얼로그 표시 중 외부 PiP 진입 및 인앱 PiP 핀치 시 음악 독 고정 동작은 실기기 미검증이다. GitHub Release 게시는 미진행이다.

## 0.21.0 배포 결과

- [v0.21.0](https://github.com/tyt0815/Replica/releases/tag/v0.21.0)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `54b3ecfd39b9426a8fe98e34ad93c21e12433ab3`, 앱 버전은 `0.21.0+53`이다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.21.0.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 64개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.21.0-release.apk`(27,763,571바이트)와 `Replica-0.21.0-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `a0d4c86d857421d173e745fc8aedd0019b389955bbfe95a9107423a9b3944b4b`로 일치했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, 최근 앱(Recents) 외부 PiP 전환, 댓글 다단계 트리 실응답 및 앱 내 업데이트 설치는 미검증이다. 다음 시작점은 실기기 업데이트 설치 후 6가지 변경 항목의 외형·제스처 확인이다.

## Android 0.21.0 영상창·독·댓글 트리·외부 PiP 개선

- [video_watch_layout.dart](apps/replica/lib/ui/video_watch_layout.dart), [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 영상창 상단 상태표시줄 배경을 테마 배경색으로 통일하고, `sheetProgress < 0.999`(PiP 드래그/애니메이션 시작) 시 즉시 투명 처리했다. 또한 패널이 닫힌 상태에서 상세 영역 스크롤이 최상단이면 아래로 스와이프해 실시간 애니메이션으로 PiP 전환하도록 연결했다.
- [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): PiP·하단 독 좌우 여백을 `8dp`(`_dockHorizontalMargin`)로 줄이고, 하단 탐색 탭 문구(`홈`/`음악`/`구독`/`검색`)를 제거해 `_dockHeight`를 `52dp`로 축소했다. 내 페이지 시청 기록 새로고침 중 빈 문구 깜빡임을 방지했다.
- [video_comments_panel.dart](apps/replica/lib/ui/video_comments_panel.dart): 댓글·답글·답글의 답글(`@멘션` 기반 2단 중첩)과 `답글 N개`/`답글 더보기`/`답글 숨기기` 버튼을 곡선 트리 연결선(`_CommentTreeNode`)으로 연결했다.
- [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt): Android 12+에서도 `onUserLeaveHint`와 `onPictureInPictureRequested`로 외부 PiP에 진입하도록 수정해 최근 앱(Recents) 전환 시에도 PiP가 동작하도록 했다. 내부 액티비티(`WebLoginActivity`, `ShortsExperimentActivity`) 실행 시에는 `suppressPipOnLeave`로 보호한다.
- [channel_page.dart](apps/replica/lib/ui/channel_page.dart): 당겨서 새로고침 중 추가 로딩 표시(`loadingMore`)가 겹치지 않도록 보강했다.
- 버전은 `0.21.0+53`이며 [릴리스 노트](releases/0.21.0.md)를 작성했다. `./scripts/check-android.ps1` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 64개·서명과 패키지·버전 검사·Release 빌드를 통과했다.

## 0.20.11 배포 결과

- [v0.20.11](https://github.com/tyt0815/Replica/releases/tag/v0.20.11)을 최신 정식 릴리스로 게시했다. 태그 커밋은 `eea7f5ae7fc457b18f51e9e6497f2a4034ebe992`, 앱 버전은 `0.20.11+52`다.
- `./scripts/release-android.ps1 -NotesFile docs/releases/0.20.11.md` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 64개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 SHA-256 대조를 완료했다.
- 첨부물은 `Replica-0.20.11-release.apk`(27,751,679바이트)와 `Replica-0.20.11-release.apk.sha256`이다. 게시 후 내려받은 APK의 SHA-256은 `dcafe501c246432239510c02e003882321da0d23933054ab6dc084705a83c07a`로 일치했다.
- 미검증 항목: 연결된 Android 실기기가 없어 Fold8 커버·내부 화면 세로·가로, 접기·펼치기, ARM64 실기기 초기 화질, 일시정지 컨트롤 탭 토글 및 앱 내 업데이트 설치는 미검증이다. 다음 시작점은 실기기 업데이트 설치 후 초기 화질·일시정지 컨트롤·새로고침 중복 로딩·내 페이지 버튼 외형 확인이다.

## Android 0.20.11 일시정지 컨트롤 탭 토글 및 초기 화질 원인 수정

- [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart): 일시정지 상태에서 자동 숨김 타이머만 비활성화하고, 화면을 탭하면 컨트롤을 숨기거나 다시 표시할 수 있도록 수정했다. 재생 재개 시 기존 3초 자동 숨김을 유지한다.
- [InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt): `SurfaceTexture` 초기 버퍼 크기를 `1920x1080`으로 설정하고, `msePlayer.load(...)` 직전에 유효한 뷰포트 크기를 `ensureInitialViewport()`로 먼저 전달해 이전 PiP 크기나 기본 360p 뷰포트가 남지 않도록 수정했다. 또한 `loadStarted`·`qualitySnapshotBeforeLoad`로 이전 영상의 잔존 `videoQuality` 상태가 새 영상의 기본 화질 적용을 방해하지 않도록 차단했다.
- [video_player_controls_test.dart](apps/replica/test/video_player_controls_test.dart), [widget_test.dart](apps/replica/test/widget_test.dart): 일시정지 상태의 자동 숨김 비활성화 및 탭 토글 검증을 갱신했다.
- 버전은 `0.20.11+52`이며 [릴리스 노트](releases/0.20.11.md)를 작성했다. `./scripts/check-android.ps1` 종료 코드 0으로 포맷·정적 분석·위젯 테스트 64개·서명과 패키지·버전 검사·Release 빌드를 통과했다.

## Android 0.20.10 선택 상태 원형 버튼 빨간 표면 복원

- `ReplicaButtonSurface`에 `color` 속성을 추가하고 `_DockCircleSurface`의 `accentActive` 상태에서 흰색 배경+빨간 테두리 대신 원래대로 불투명 빨간 표면(`replicaAccentColor`, `BorderSide.none`)을 사용하도록 수정했다. 내 페이지 버튼 선택 시 빨간·흰색 이중 외곽선이 보이던 문제와 편집 전체 선택 버튼의 전경색을 함께 복원했다.
- `apps/replica/test/widget_test.dart`에서 내 페이지 버튼 선택·비선택 시의 `ReplicaButtonSurface` 색상과 테두리 상태를 검증하도록 추가했다.
- 버전은 `0.20.10+51`이다. `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷·정적 분석·위젯 테스트 64개·서명과 패키지·버전 검사·Release 빌드를 통과했다. 산출물은 `dist/Replica-0.20.10-release.apk`와 해당 `.sha256`이다. 실기기 검증 및 GitHub Release 게시는 미진행이다.

## Android 0.20.9 전 영역 당겨서 새로고침 중복 로딩 제거

- `_VideoFeed` 기반 화면(홈·구독·시청 기록·계정 재생목록)을 공통 헬퍼 `_buildRefreshableVideoFeed`로 통합해 항상 `pullToRefresh: true`로 동작하도록 구조화했다.
- 내 페이지(`_refreshMyPage`, `_AccountPlaylistFeed`), 음악 탭(`_refreshLibrary`, `_popularMusicRefreshing`), 인기 음악 재생목록 상세(`_loadMusicPlaylist`), 보관함 재생목록 상세(`_loadPlaylistTracks`, `_refreshingPlaylistIds`), 채널 페이지(`channel_page.dart`, `_refreshing`) 모두 당겨서 새로고침 중 기존 콘텐츠를 유지하고 `RefreshIndicator` 원형 표시만 띄우도록 수정했다.
- `widget_test.dart`(내 페이지·구독·음악 탭)와 `v015_features_test.dart`(채널 페이지)에 당겨서 새로고침 중 단일 로딩 표시와 목록 유지·교체를 검증하는 회귀 테스트 2건을 추가했다.
- 버전은 `0.20.9+50`이다. `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷·정적 분석·위젯 테스트 64개·서명과 패키지·버전 검사·Release 빌드를 통과했다. 산출물은 `dist/Replica-0.20.9-release.apk`(27,751,375바이트, SHA-256 `2e55933f6db90dc7fe16567d575ad1d4028483201c99e08faed2d9757ac3bfae`)와 해당 `.sha256`이다.
- 실행 시점에 연결된 Android 기기가 없어(`adb: no devices/emulators found`) 실기기 설치와 Fold8 커버·내부 화면 세로·가로, 접기·펼치기 검증은 미검증이다. 내부 데이터 형식 변경과 새 API·네트워크 기능 추가는 없으며 GitHub Release는 게시하지 않았다. 다음 시작점은 Fold8 실기기 설치 후 각 탭·채널 당겨서 새로고침 외형 확인이다.

## Android 0.20.8 영상·PiP 버튼 스타일 원복

- 아크릴 재질(배경 블러)이 아니었던 영상 재생/일시정지 버튼(`VideoPlaybackButton` / `PlayerCircleButton`)과 PiP 재생·닫기 버튼을 기존 반투명 검정 배경(영상 `0.41`, PiP 재생 `0.205`, PiP 닫기 `0.27`)과 흰색 아이콘으로 원복했다. 하단 탐색 독·음악 미니 플레이어·뒤로 가기 버튼의 불투명 흰색 표면과 `BackdropFilter` 제거 상태는 유지한다.
- `apps/replica/test/widget_test.dart`의 PiP 버튼 검사를 반투명 검정 배경(`mediaOpacity: 0.205`, 닫기 `alpha: 0.27`)과 `BackdropFilter` 없음 검사로 갱신했다.
- 버전은 `0.20.8+49`다. `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷·정적 분석·위젯 테스트 62개·서명과 패키지·버전 검사·Release 빌드를 통과했다. 산출물은 `dist/Replica-0.20.8-release.apk`(27,749,539바이트, SHA-256 `19ad3fbe1e3cf58605497eb426f64c1253b9811e3b819df70f858bfda709ea3d`)와 해당 `.sha256`이다.
- 연결된 Fold8(SM-F971N)에 기존 `0.20.7+48` 위로 `0.20.8+49` Release APK를 덮어쓰기 설치하고 앱 실행을 확인했다. 커버·내부 화면의 세로·가로 조합, 실제 접기·펼치기, 물리적 오디오 청취는 미검증이다. 내부 데이터 형식 변경과 새 API·네트워크 기능 추가는 없으며 GitHub Release는 게시하지 않았다. 다음 시작점은 사용자 실기기 외형 확인과 내부 화면 검증이다.

## Android 0.20.7 아크릴 표면 제거

- 사용자 요청에 따라 하단 탐색창·음악 미니 플레이어·원형 버튼·뒤로 가기 버튼에서 배경 블러와 반투명 그라데이션을 제거했다. `ReplicaButtonSurface`의 불투명 흰색 Material 표면을 공유한다. 영상·PiP 재생 버튼과 닫기 버튼도 흰색 배경과 어두운 아이콘으로 변경했다. 선택 강조색은 유지한다.
- 다크 테마에서도 해당 버튼 표면은 흰색이다. 탐색 아이콘과 음악 제목·아티스트·재생 조작, 선택 편집 버튼의 전경색을 맞췄다. `lib`에 `BackdropFilter`, `BackdropGroup`, `ImageFilter`가 남지 않은 것을 검색으로 확인했다. 기존 위젯 테스트의 PiP 버튼 검사를 불투명 흰색 표면·블러 없음 검사로 갱신했다.
- `./scripts/check-android.ps1` 종료 코드 0으로 의존성 복원·포맷·정적 분석·위젯 테스트 62개·서명과 패키지·버전 검사·Release 빌드를 통과했다. 산출물은 `dist/Replica-0.20.7-release.apk`(27,749,367바이트)와 해당 `.sha256`이다.
- Fold8 커버 화면에 기존 설치 위로 `0.20.7+48`을 설치했다. 라이트 세로, 다크 세로·가로에서 흰색 표면과 아이콘 대비, PiP 영상 갱신을 화면으로 확인했다. 시스템 설정을 원래 라이트·세로 고정으로 복원했다. PiP 재생 중 스와이프 6회 왕복의 앱 SurfaceView 평균은 113.586·116.307fps였다. 이전 버전과 영상·목록이 달라 직접적인 동일 조건 비교는 아니다.
- 내부 화면·실제 접기·펼치기와 물리적 오디오 청취는 미검증이다. 데이터 형식 변경과 새 API·네트워크 기능 추가는 없다. GitHub Release 게시 없이 기기 확인용 빌드만 설치했다. 다음 시작점은 사용자 외형 확인과 내부 화면 검증이다.

## Android 0.20.6 배경 블러 최적화

- 버전은 `0.20.6+47`이다. 하단 배경 블러를 유지하면서 강도를 16에서 4로 줄였다. `_buildDockShell` 안의 서로 겹치지 않는 원형 버튼·캡슐만 `BackdropGroup`으로 묶고 `BackdropFilter.grouped`를 사용한다. 다른 줄의 음악 독이나 팝업과 공유하지 않는다.
- Fold8(SM-F971N) 커버 세로 화면에서 임시 Release 비교 APK로 기존 67.3~76.2fps, 전체 그룹화·강도 16은 96.2~99.3fps, 전체 그룹화·강도 8은 108.6~109.8fps, 전체 그룹화·강도 4는 113.5~115.4fps를 관찰했다. 최종 구현은 공유 범위를 같은 줄로 제한했고, 별도 영상에서 98.9·98.1fps를 확인했다. 같은 좌표의 스와이프 6회 왕복 중 앱 SurfaceView 평균이며 모든 장면의 성능을 보장하는 수치는 아니다.
- 최종 Release APK를 기존 설치본 위에 설치했다. 커버 화면의 세로·가로 전환 및 라이트·다크에서 PiP 영상이 계속 갱신되는 화면과 독 외형을 확인했다. 시스템 설정은 기존 라이트·세로 고정 상태로 복원했다. 내부 화면과 실제 접기·펼치기, 물리적 오디오 청취와 정확한 재생 위치 유지 수치는 미검증이다.
- `scripts/check-android.ps1`의 네이티브 명령 실행은 PowerShell에서 SDK 경고 때문에 중단되지 않도록 수정했다. 명령 탐색은 실패 즉시 중단하고 실제 명령 종료 코드는 계속 검사한다. 경고·정상 종료, 종료 코드 5, 없는 명령의 동작을 각각 확인했다.
- 최종 `./scripts/check-android.ps1` 종료 코드 0: 의존성 복원, 포맷, 정적 분석, 위젯 테스트 62개, 서명·패키지·버전 검사와 Release 빌드를 통과했다. 산출물은 `dist/Replica-0.20.6-release.apk`(27,751,239바이트)와 해당 `.sha256`이다.
- 내부 데이터 형식 변경과 새 API·네트워크 기능 추가는 없다. GitHub Release는 게시하지 않았다. 다음 시작점은 내부 화면·접기 전환과 장시간 PiP 스크롤의 검증이다.

## 영상 PiP 스크롤 성능 분석 (2026-12-02)

- 추가 진단에서 주요 원인을 확인했다. 같은 영상 PiP를 재생하며 플랫폼 뷰·텍스처·블러를 개별 전환했다. 기본 설정은 61~71fps, 하단 배경 블러만 끄면 116~121fps로 회복했다. 텍스처 그리기만 생략해도 115~119fps로 회복했지만 플랫폼 뷰 그리기만 생략해서는 저하가 남았다. 영상 텍스처와 하단 독의 여러 `BackdropFilter`가 함께 합성되는 비용을 먼저 줄여야 한다.
- 두 번째 영상에서 원형 독 블러 해제 76.3fps, 캡슐 독 블러 해제 98.8fps, 텍스처 필터 `low` 변경 105.6fps, 기본 설정 복귀 65.3fps, 전체 독 블러 해제 120.7fps를 관찰했다. 짧은 구간 평균이며 GPU 내부 패스는 미추적이다.
- 임시 Release 진단 APK 2개를 빌드·설치해 비교한 뒤 진단 코드를 제거했다. 기기는 기존 정식 `0.20.5+46` APK로 복원했다. 제품 코드 변경과 새 배포는 없다. 다음 시작점은 영상 표시 중 하단 블러 비용을 줄이는 수정과 커버·내부 화면 전체 조합의 회귀 검증이다. 상세 근거와 제외한 측정은 [분석 문서](video-pip-performance.md)에 있다.

- Fold8(SM-F971N)의 설치된 Release `0.20.5+46`에서 앱 내부 PiP와 홈 스크롤을 비교했다. SurfaceFlinger의 앱 레이어 평균은 PiP 재생 72.6~86.0fps, 일시정지 75.6~82.7fps, PiP 닫음 117.7fps였다. 짧은 수동 입력 구간의 관찰이며 Flutter UI/Raster 시간은 미측정이다.
- 일시정지에서도 저하가 남아 재생 상태 알림만으로 설명되지 않는다. 플랫폼 뷰와 영상 텍스처가 포함된 합성 경로를 우선 조사한다. 특정 요소의 주원인 여부는 미확정이다.
- [측정 조건과 분석](video-pip-performance.md)에 근거와 한계를 기록했다. 다음 시작점은 플랫폼 뷰·텍스처·블러를 각각 분리한 비교 빌드와 Profile 추적이다. 커버·내부 화면의 세로·가로 전체 조합은 미검증이다.
- 제품 코드는 변경하지 않았고 빌드·릴리스는 수행하지 않았다.

## 0.20.5 배포 결과

- [v0.20.5](https://github.com/tyt0815/Replica/releases/tag/v0.20.5)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `bc995d0abdbae529873922de4460f0671eb4038b`, 앱 버전은 `0.20.5+46`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.20.5.md`로 포맷·정적 분석·테스트 62개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.20.5-release.apk`(27,748,259바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `c1929d60b6f6ca65c6be29a99fd0ae1c84d8f962482235c636980ce4e83c23be`로 일치했습니다.
- 이번 버전에 포함된 주요 변경:
  - 0.20.5: 분할 화면 음악창·영상창 교대 시 프레임별 위젯 재구성 제거 및 영상·PiP 텍스처의 재생 위치 구독 분리.
  - 0.20.4(미게시분 포함): `video_player_controls.dart`에서 애니메이션 진행도 0일 때 터치 감지 위젯 교체 제거로 첫 드래그에서 전체화면 제스처가 끊기는 문제 수정.
- Fold8·ARM64 실기기와 실제 로그인 계정의 전체화면 제스처·분할 화면 프레임 시간 비교·앱 내 업데이트 설치는 연결된 기기가 없어 미검증입니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## Android 0.20.5 영상 UI 최적화

- 분할 화면에서 음악창과 영상창을 교대할 때 애니메이션 프레임마다 두 창을 다시 구성하던 작업을 제거했습니다. 영상·PiP 텍스처는 재생 위치 갱신과 별도로 텍스처 ID와 화면 비율 변경을 구독합니다.
- `./scripts/check-android.ps1`로 포맷, 정적 분석, 위젯 테스트 62개, 서명된 Release APK `0.20.5+46` 검사를 통과했습니다.
- 연결된 Android 기기가 없어 프레임 시간과 체감 개선 정도는 미측정입니다. 다음 검증은 Fold8 커버·내부 화면에서 재생 중 전체화면과 분할 화면을 전환하며 이전 버전과 프레임 시간을 비교하는 것입니다.

## Android 0.20.4 전체화면 제스처 수정

- 버전은 `0.20.4+45`입니다. [릴리스 노트](releases/0.20.4.md)를 준비했으며 GitHub Release는 게시하지 않았습니다. 내부 데이터 형식 변경은 없습니다.
- `video_player_controls.dart`에서 애니메이션 진행도가 0일 때 변환 위젯을 제거하던 분기를 없앴습니다. 첫 드래그의 화면 갱신 때 터치 감지 위젯이 교체되어 제스처가 끊기는 원인을 수정했습니다. 손가락 이동에 따른 기존 애니메이션을 유지합니다.
- `video_player_controls_test.dart`의 드래그를 여러 프레임으로 나누고 프레임마다 터치 감지 위젯이 유지되는지 검사합니다. 수정 전 위젯 교체로 실패하는 것을 재현했습니다. 수정 후 위·아래 한 번씩의 제스처로 진입·해제하는 회귀 테스트를 포함한 전체 테스트 62개와 정적 분석·포맷 검사가 통과했습니다.
- `adb devices`에 연결된 기기가 없습니다. Fold8 커버·내부 화면의 세로·가로, 접기·펼치기, ARM64 오디오 출력·재생 위치·세션 유지와 업데이트 설치는 미검증입니다. 다음 시작점은 Release 산출물로 실기기 제스처와 재생 연속성을 확인하는 것입니다.
- 새 API나 네트워크 기능은 필요하지 않아 추가하지 않았습니다.
- `./scripts/check-android.ps1` 최종 종료 코드 0으로 포맷·정적 분석·테스트 62개·서명된 Release 빌드·인증서·패키지·버전 검사가 통과했습니다. 산출물은 `dist/Replica-0.20.4-release.apk`와 해당 `.sha256`입니다. 기존 개발 도구의 MinGW 경로를 지정해 빌드를 완료했습니다.

## 0.20.3 배포 결과

- [v0.20.3](https://github.com/tyt0815/Replica/releases/tag/v0.20.3)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `cca5ef87fbe5704d6e6352a09dd3d8825faf2a23`, 앱 버전은 `0.20.3+44`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.20.3.md`로 포맷·정적 분석·테스트 62개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.20.3-release.apk`(27,744,687바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `bc776be6fc47da7ae24b7581fc7518f8bb92f388c6c965c49b897d3f633b369d`로 일치했습니다.
- 이번 버전에 포함된 주요 변경:
  - `replica_theme.dart` 및 `ReplicaFontSize` 공통 폰트 토큰 적용과 `AGENTS.md` 규칙 기록.
  - [MainActivity.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/MainActivity.kt)·[InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt): 영상 재생 중 `FLAG_KEEP_SCREEN_ON`·`keepScreenOn` 화면 꺼짐 방지 적용.
  - [InlineVideoView.kt](apps/replica/android/app/src/main/kotlin/io/replicamedia/replica/InlineVideoView.kt)·[video_watch_layout.dart](apps/replica/lib/ui/video_watch_layout.dart): Flutter `TextureRegistry.SurfaceTextureEntry` 기반 단일 GPU 텍스처 공유(`InlineVideoSurface` + `InlineVideoMirror`)로 영상창·PiP 전환 중 오디오는 단일 유지하면서 양쪽 모두 라이브 영상 동시 재생 구현.
  - [video_watch_layout.dart](apps/replica/lib/ui/video_watch_layout.dart): 라이트 테마에서 영상창 하강 시 상태표시줄 흰 여백이 보이던 문제를 검은 배경으로 수정.
  - [replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart): 분할 화면 재생창(영상 ↔ 음악) 전환 시 기존 창 하강 + 새 창 덮어 상승 및 탐색창 하단 PiP/음악 독 동기 전환 애니메이션 추가.
  - [video_player_controls.dart](apps/replica/lib/ui/video_player_controls.dart): 영상창 위로 스와이프(전체화면 진입)·전체화면 아래로 스와이프(전체화면 해제) 실시간 제스처 애니메이션 추가.
- Fold8·ARM64 실기기와 실제 로그인 계정의 단일 텍스처 동시 라이브 재생, 화면 꺼짐 방지, 분할 화면 전환, 전체화면 제스처 및 앱 내 업데이트 설치는 미검증입니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## Android 0.20.2 테마 파일명 정리 및 공통 폰트 크기 토큰화

- `apps/replica/lib/theme/replica_music_theme.dart`를 [replica_theme.dart](apps/replica/lib/theme/replica_theme.dart)로 변경하고, 앱 전체 공통 타이포그래피 토큰 `ReplicaFontSize` (`pageHeader` 34, `displayTitle` 21, `sheetTitle` 19, `videoTitle` 17.5, `sectionTitle` 16.5, `body` 14.5, `bodyCompact` 14, `action` 13.5, `meta` 13, `caption` 12.5, `badge` 12, `microBadge` 9.5)를 정의했습니다.
- 영상 재생창([video_watch_layout.dart](apps/replica/lib/ui/video_watch_layout.dart)), 댓글창([video_comments_panel.dart](apps/replica/lib/ui/video_comments_panel.dart)), 자세히창([video_description_panel.dart](apps/replica/lib/ui/video_description_panel.dart)), 채널·게시물([channel_page.dart](apps/replica/lib/ui/channel_page.dart)), 영상 피드 카드([video_feed_card.dart](apps/replica/lib/ui/video_feed_card.dart)), 탭 헤더([replica_music_app.dart](apps/replica/lib/ui/replica_music_app.dart))의 텍스트 크기를 `ReplicaFontSize` 토큰으로 통일했습니다.
- [AGENTS.md](AGENTS.md)에 새 화면·컴포넌트 작성 시 `ReplicaFontSize` 토큰을 사용하도록 지침을 기록했습니다.
- 버전은 `0.20.2+43`입니다. `./scripts/check-android.ps1`로 포맷·정적 분석·위젯 테스트 62개·서명된 Release 빌드·패키지 검사를 통과했습니다. 결과물은 `dist/Replica-0.20.2-release.apk`와 `.sha256`(`b2310d587d779f44c8950f22c0e9f8dcb451f52afbfca0b4dc7336ac7d870d55`)입니다. GitHub Release에는 아직 게시하지 않았습니다.
- 미검증 항목: Fold8·ARM64 실기기의 커버/내부 디스플레이에서의 통일된 글자 크기 비율과 가독성은 미검증입니다. 다음 시작점은 실기기 검증 및 배포 요청 시 `v0.20.2` 게시입니다.

## 0.20.1 배포 결과

- [v0.20.1](https://github.com/tyt0815/Replica/releases/tag/v0.20.1)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `1f9d385970ec52f388b5a829017b9f565eb5f407`, 앱 버전은 `0.20.1+42`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.20.1.md`로 포맷·정적 분석·테스트 62개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.20.1-release.apk`(27,719,547바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `a35b775526d9d419e073b93057bdd281887539140c098377fecee2b16d697311`로 일치했습니다.
- Fold8 실기기의 커버·내부 화면과 접기·펼치기, ARM64 출력, 실제 계정의 쇼츠 기록 분류 및 앱 내 업데이트 설치는 미검증입니다. 네이티브 플레이어의 쇼츠 기록 전송은 구현하지 않았습니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## 0.20.1 배포 재개 및 인증 대기

- 네트워크 접근이 허용된 환경에서 배포를 재개했습니다. 원본 `.git`의 쓰기 제한은 남아 있어 같은 원격 커밋에서 별도 체크아웃을 만들고 검증한 변경만 복사했습니다. 원본 작업 디렉터리는 그대로 보존했습니다.
- YMusic 서브모듈은 기존 `62984b6def759dc3e0a7b6c1b820f76dc949d38d`를 유지합니다. 별도 체크아웃 `.tools/release-worktree-0201`에 구현 커밋 `307c97d`를 만들었습니다. 원본 `.git`과 미커밋 변경은 수정하지 않았습니다.
- 별도 체크아웃에서 `scripts/check-android.ps1`의 포맷·정적 분석·테스트 62개·Release 빌드·서명·패키지·버전 검사를 모두 통과했습니다. SDK·Gradle·Pub·npm 캐시는 작업 공간의 무시되는 도구 디렉터리를 사용했습니다. TypeScript 5.9.3과 esbuild 0.25.12를 포함한 고정 도구 버전을 유지했습니다.
- 재빌드 APK는 `dist/Replica-0.20.1-release.apk`(27,719,723바이트)이며 SHA-256은 `93ec0638f624441ca53e6af8bf580c7b1ff21d2f785be19546daff470ac97b3d`입니다. 별도 체크아웃의 `dist/`에도 같은 APK와 체크섬을 보관했습니다.
- `git push origin main`은 GitHub 자격 증명을 얻지 못해 실패했습니다. `gh auth status`는 활성 계정의 저장된 토큰이 유효하지 않다는 HTTP 401을 반환했습니다. 공개 저장소 조회만 가능하며 인증된 쓰기 권한은 확인되지 않았습니다. 로컬 CLI 재로그인이 필요하고 토큰을 대화나 저장소에 넣으면 안 됩니다.
- 별도 체크아웃의 `scripts/release-android.ps1 -NotesFile docs/releases/0.20.1.md`는 검증 커밋이 원격 `main`에 없다는 검사에서 중단됐습니다. 원격 `main`은 여전히 `3cf9849`, 최신 공개 릴리스는 `v0.19.1`이며 태그·게시·게시된 APK 다운로드 검증은 완료하지 않았습니다.
- 다음 시작점: CLI 재로그인을 확인하고 별도 체크아웃에서 안전하게 원격을 갱신한 뒤 `main`을 푸시합니다. 기존 배포 서명 설정을 지정하고 위 릴리스 스크립트를 실행합니다. 게시 후 태그 커밋과 APK·체크섬 다운로드 결과를 확인하고 원본 작업 디렉터리를 덮어쓰지 않은 상태로 결과를 인계합니다.

## 0.20.1 UI 수정 및 배포 준비

- 버전은 `0.20.1+42`이며 [릴리스 노트](releases/0.20.1.md)에 이번 수정과 아직 게시하지 못한 0.20.0 변경을 함께 기록했습니다.
- PiP 재생·닫기 버튼 배경의 불투명도를 각각 절반으로 줄였습니다. 일시정지 중인 영상은 일반·전체화면에서 컨트롤을 항상 표시하며 재생을 재개하면 자동 숨김을 적용합니다.
- 홈의 당겨서 새로고침 상태를 최초·추가 로딩과 분리했습니다. 진행 중에는 기존 목록과 원형 새로고침 표시를 유지하고, 새 목록을 받으면 교체합니다. 목록 내부 로딩 표시를 동시에 띄우지 않습니다.
- 독 전체에 적용하던 공통 이동을 제거했습니다. 음악 독에는 음악창 진행도만, PiP에는 영상창 진행도만 적용합니다. 탭 독·내 페이지 버튼·반대쪽 독은 고정합니다. 이동 거리는 해당 독의 높이와 하단 영역으로 계산합니다. 전환 중 PiP는 썸네일을 표시하고 실제 영상 표면은 한 개만 유지합니다.
- 위젯 검증은 일시정지 상태의 초기 표시·탭·재생 재개와 자동 숨김, 홈 새로고침 중 기존 목록 보관·단일 로딩 표시·완료 후 교체, PiP 버튼 불투명도, 음악/영상 창을 열고 내리는 중간 프레임의 독·탭·내 페이지 좌표, 기존 영상 표면 유지에 초점을 맞춥니다.
- 검증: `scripts/check-android.ps1`의 포맷·정적 분석·테스트 62개·서명된 Release 빌드·패키지·버전·인증서 검사를 통과했습니다. 항상 표시되는 컨트롤을 피해서 제스처가 실제 영상 영역에 전달되도록 테스트의 입력 좌표도 수정했으며, 전체 테스트 62개를 경고 없이 다시 통과했습니다. 기존 Fold8 네 가지 논리 크기와 테마 검증도 포함합니다.
- 당시 APK는 27,719,547바이트, SHA-256은 `a35b775526d9d419e073b93057bdd281887539140c098377fecee2b16d697311`이었습니다. 이후 별도 체크아웃에서 생성한 현재 재빌드 산출물은 위 배포 재개 항목을 참조합니다. Android 15 x86_64 에뮬레이터에서 `0.20.0+41` 위에 업데이트 설치했고 `0.20.1+42` 실행, 홈 당겨서 새로고침과 오류 후 UI 유지를 캡처로 확인했습니다. 실제 YouTube 요청은 네트워크 제한으로 실패했으므로 재생 상태와 독 전환은 위젯 테스트로 검증했습니다. Fold8·ARM64 실기기와 실제 계정 검증은 남아 있습니다.
- Git·배포: `git fetch`는 `.git/FETCH_HEAD`, `git add`는 `.git/index.lock` 쓰기 권한 오류로 실패했습니다. `scripts/release-android.ps1 -NotesFile docs/releases/0.20.1.md`는 미커밋 작업 트리 검사에서 중단됐습니다. GitHub CLI 조회도 네트워크 소켓 권한 오류로 실패했습니다. 이전 연결 도구의 커밋 차단 원인은 아래 0.20.0 인계와 같으며 승인 정책은 여전히 `never`입니다. 연결된 읽기 도구로 원격 `main`이 `3cf9849`이고 최신 공개 릴리스가 `v0.19.1`임을 다시 확인했습니다. 커밋·푸시·태그·게시·게시된 첨부물 다운로드 검증은 완료하지 않았습니다.
- 다음 시작점은 변경과 원격 상태를 확인한 뒤 Git·GitHub 연결이 가능한 환경에서 커밋·푸시하고 위 릴리스 스크립트로 게시하는 것입니다. 기존 서명 설정을 그대로 사용해야 하며 배포 키나 계정 정보는 저장소에 추가하지 않습니다. 새 네트워크 API를 추가하거나 구현 부재로 제외한 이번 요청 항목은 없습니다.

## 0.20.0 작업 및 배포 준비

- 앱 버전은 `0.20.0+41`입니다. [릴리스 노트](releases/0.20.0.md)를 준비했습니다. 아직 게시하지 않았습니다.
- 채널 탭은 `PageView`로 손가락을 따라 이동합니다. 탭별 목록·정렬·페이지 커서·오류 상태를 채널 창 수명 동안 보관하고, `PageStorageKey`로 스크롤 위치를 복원합니다. 새로고침은 선택한 탭만 다시 조회합니다. 스크롤 후에도 첫 탭이 뒤로가기 버튼에 가려지지 않도록 상단 영역을 분리했습니다.
- 채널 새로고침은 고정된 탭 구분선 아래에서 표시합니다. 홈·내 페이지·음악·구독과 목록 화면은 공통 제목 헤더 높이를 기준으로 표시 위치를 정합니다. 구독 목록이 짧거나 비어 있어도 당겨서 새로고침할 수 있습니다.
- `ChannelPostImages`는 한 장과 여러 장의 사진 폭을 동일하게 유지합니다. 첫 사진의 원본 비율로 높이를 계산하고, 사진별 순서 표시와 인접 사진 일부를 제공합니다. 사진 선택 위치도 채널 창 안에서 보관합니다.
- 제공된 1248×1972px 참고 이미지의 글자 영역 높이는 채널명 65px, 핸들 31px, 탭 36px, 게시물 본문 42px로 측정했습니다. 참고 비율에 맞춰 채널명 24sp·탭/본문 16sp와 메타데이터 14sp, 배너 6:1 비율을 적용했습니다. 사진·폰트의 물리 크기를 실기기와 대조한 결과는 아닙니다.
- 앱 내부 PiP의 기본 위치는 우하단이며, 기본 폭은 음악 독과 현재 공간이 허용하는 최대 폭입니다. 실제 PiP 폭과 목록 하단 여백은 공통 계산을 사용합니다. 영상을 닫은 뒤 새로 열 때도 새 기본값을 적용합니다.
- 댓글·더보기 패널에서 공통 닫기 제스처가 내부 스크롤에 `jumpTo(0)`을 호출하던 코드를 제거했습니다. 두 패널을 스크롤한 뒤 헤더를 끌었을 때 실시간 이동과 스크롤 유지, 제스처 취소 후 위치 복원을 검증했습니다.
- 라이브 프로필 테두리에서 중복 안쪽 여백을 제거하고 일반 프로필과 같은 사진 위젯을 사용합니다. 사진 경계가 2dp 테두리의 안쪽 경계에 정확히 닿는지 위젯 좌표로 검증합니다.
- 채널 Shorts 탭의 영상 선택은 검증용 `ShortsExperimentActivity`를 엽니다. Replica 로그인에 쓰는 WebView 쿠키 저장소로 `https://m.youtube.com/shorts/<id>`를 재생합니다. 음악과 기존 네이티브 영상은 먼저 일시정지합니다. 이 변경은 공식 웹 쇼츠 경로의 기록 분류를 비교하기 위한 것이며, 네이티브 플레이어의 쇼츠 기록 전송 구현은 아닙니다.
- 사용자의 최종 요청에 따라 분할 탐색창은 기존 `360dp`를 유지합니다. 실기기 측정값 없이 물리 크기 기준을 추정하는 변경은 제외했습니다. 내부 데이터 형식은 바꾸지 않았습니다.
- 검증: `scripts/check-android.ps1`의 Dart 포맷·정적 분석·Flutter 테스트 59개·서명된 Release 빌드·패키지·버전·인증서 검사를 모두 통과했습니다. 채널 탭의 드래그 도중 위치·캐시 재사용·탭별 새로고침·스크롤 복원, 사진 크기/옆면/선택 보관, 네 개 메인 탭의 새로고침 표시 위치, PiP 기본값과 기존 재생 세션 유지, 두 패널 헤더 드래그의 스크롤 유지, 라이브 원형 테두리의 좌표를 확인했습니다. 채널은 360×840·840×360·710×840·840×710 논리 크기와 라이트·다크 테마로 위젯 검증했습니다.
- 최종 APK는 `dist/Replica-0.20.0-release.apk`(27,719,059바이트)와 해당 `.sha256`입니다. SHA-256은 `7bd0016f895d3a0bf3297e1327e760a45a3a108775b04ffbeacac807892836e6`입니다. Android 15 x86_64 에뮬레이터의 기존 `0.11.0+26` 위에 덮어 설치했고 `0.20.0+41` 실행과 음악 화면의 헤더 아래 새로고침 표시를 캡처로 확인했습니다. 에뮬레이터 네트워크 요청은 실패해 실제 YouTube 재생·계정 검증은 하지 못했습니다. 검증 후 에뮬레이터를 종료했습니다.
- 공유 SDK에 쓰기 권한이 없어 저장소의 무시되는 도구 디렉터리에 SDK와 Gradle 캐시 사본을 사용했습니다. 배포 서명은 기존 설정 파일을 참조하며 키와 자격 증명은 저장소에 추가하지 않았습니다.
- Git 제약: 원본 `.git` 쓰기가 차단되어 `git fetch`는 `FETCH_HEAD`, `git add`는 `index.lock` 생성 권한 오류로 실패했습니다. 로컬 변경은 작업 디렉터리에 보존했습니다. 연결된 GitHub 도구로 원격 `main`이 로컬 기준 커밋 `3cf9849`와 같고 최신 공개 릴리스가 `v0.19.1`임을 확인했습니다. GitHub CLI의 API 호출은 네트워크 소켓 권한 오류로 실패했습니다. 연결 도구에는 Release APK 첨부 업로드 기능이 없습니다.
- GitHub 연결 도구로 변경 파일 16개의 트리 객체를 생성했지만 `create_commit`은 `MCP tool call requires approval, but approval policy is never` 오류로 차단됐습니다. 커밋·브랜치 참조 갱신은 실행하지 못했습니다. 원격 `main`과 배포본은 변경하지 않았습니다.
- 게시: `scripts/release-android.ps1 -NotesFile docs/releases/0.20.0.md`는 로컬 커밋을 만들 수 없어 작업 트리 검사에서 중단됩니다. 태그·Release 게시·게시된 첨부물 다운로드 검증은 완료하지 않았습니다.
- 다음 시작점: Git 및 GitHub CLI 연결이 허용되는 환경에서 로컬·원격 커밋 상태를 확인한 뒤 릴리스 스크립트로 게시와 첨부물 해시를 확인합니다. 실제 로그인 계정의 쇼츠 기록 분류, Fold8 커버/내부의 세로·가로 및 접기·펼치기, ARM64 출력·복귀·중단, 앱 내 업데이트는 미검증입니다.

## 0.19.1 배포 결과

- [v0.19.1](https://github.com/tyt0815/Replica/releases/tag/v0.19.1)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `080cc6f08eb6849e6013a07c947d4027c23d0d2d`, 앱 버전은 `0.19.1+40`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.19.1.md`로 포맷·정적 분석·테스트 52개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.19.1-release.apk`(27,626,503바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `c3a4e227c7e3cb76b4ec208451d4df58ed2ec35b28c6125e1f72f19f645590a6`로 일치했습니다.
- 이번 버전에 포함된 주요 변경:
  - [replica_back_button.dart](apps/replica/lib/ui/replica_back_button.dart)에 `ReplicaFloatingBackOverlay`를 추가해 앱 내 모든 서브 페이지의 뒤로가기 버튼이 스크롤을 내려도 좌상단에 떠서 따라오도록 수정하고, 채널 페이지 상단의 작은 채널명 헤더를 제거했습니다.
  - 음악 독 최소 너비를 `186dp`로 보정해 PiP 공존 시에도 이전곡·재생/일시정지·다음곡 3버튼을 모두 유지하고 제목·아티스트 영역만 0까지 축소되도록 수정했습니다. PiP 핀치 시 좌측이면 좌하단 고정 후 우상단으로, 우측이면 우하단 고정 후 좌상단으로 확장됩니다.
  - 채널 소개 미리보기를 `'더보기'` 인라인 배치로 변경하고, 앱 내 모든 바텀시트(`showModalBottomSheet`)를 제거해 분할 화면 대응 다이얼로그로 통일했습니다.
  - `설정 > 품질` 화질 항목 탭 시 다이얼로그가 열리지 않던 버그(`_showPaneDialog` 전환)를 수정하고, 설정 메인 항목에만 아이콘을 유지해 세부 항목의 아이콘을 제거했습니다.
  - [ReplicaBackend.kt](apps/replica/android/replica-backend/src/main/kotlin/io/replicamedia/replica/backend/ReplicaBackend.kt)에서 구독 탭과 구독 채널 필터 피드가 최신 업로드 순(내림차순)으로 정렬되도록 수정하고, `구독 > 전체` 목록 각 항목 우측에 `구독 취소`/`구독` 버튼을 추가했습니다.
- Fold8·ARM64 실기기와 실제 로그인 계정의 플로팅 뒤로가기·PiP 핀치·구독 최신순 정렬·앱 내 업데이트 설치는 미검증입니다. 채널 멤버십 가입은 YouTube 결제·멤버십 API 부재로 구현하지 않았습니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## 0.19.0 배포 결과

- [v0.19.0](https://github.com/tyt0815/Replica/releases/tag/v0.19.0)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `ac6918630caa95b75ff967ceeee862df275e5ccd`, 앱 버전은 `0.19.0+39`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.19.0.md`로 포맷·정적 분석·테스트 52개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.19.0-release.apk`(27,647,075바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `d21ac556007e84a869676ee05fd20bcef72c92ec38e702c3a6663251200bac35`로 일치했습니다.
- 이번 버전에 추가된 주요 변경:
  - 분할 화면에서 댓글창을 열 때 영상 높이가 줄어들던 문제 수정, 홈 피드 채널 프로필 탭 시 `video_details` 폴백 조회로 채널 이동(영상 오재생 방지), 라이브 썸네일 배지 우하단 이동.
  - [replica_back_button.dart](apps/replica/lib/ui/replica_back_button.dart) 추가 및 앱 내 모든 페이지 뒤로가기 버튼을 플로팅 원형 버튼 스타일로 통일.
  - 음악 독의 제목·아티스트를 PiP 공존 시에도 제거하지 않고 남은 너비에 맞춰 축소 표시, 인앱 PiP 두 손가락 핀치 실시간 크기 조절(최소: 기본 크기, 최대: 음악 독 텍스트 0 너비 또는 음악 독 부재 시 하단 독+내 페이지 버튼 전체 너비), 기본 위치 좌하단·최소 크기 적용 및 PiP 완전 종료 시 초기화(세션 유지 중에는 크기·위치 유지).
  - 음악 독 ↔ PiP 위치 변경, 음악창 열기/닫기(`from/to 음악독`), 분할 화면 좌우 변경의 실시간 제스처 추종 애니메이션 구현 및 `RepaintBoundary`·`ValueListenableBuilder` 분리(`Opacity`+`BackdropFilter` 제거)로 프레임당 리빌드 최적화.
  - PiP 위로 스와이프 시 사라지던 버그 수정 및 음악 독 아래로 스와이프 닫기 시 오디오 일시정지 연동.
- Fold8·ARM64 실기기와 실제 로그인 계정의 실시간 제스처·핀치 리사이즈·px 분할 여백·커뮤니티 게시물·앱 내 업데이트 설치는 미검증입니다. 채널 멤버십 가입은 YouTube 결제·멤버십 API 부재로 구현하지 않았습니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## Android 0.18.0 채널 소개·링크·게시물, 탭독 순서·아이콘, px 분할 여백 및 영상 다이얼로그

- `InnertubeSupplement`와 `ReplicaBackend`에 `channel_page` 보조 정보(`extra`), `channel_about`, `channel_posts` 작업을 추가했습니다. [channel_page.dart](apps/replica/lib/ui/channel_page.dart)에 채널 소개 미리보기(`...더보기`), 외부 링크 요약과 클릭 가능한 채널 정보 시트(외부 브라우저 열기), 커뮤니티 `게시물` 탭(본문 펼치기·이미지·좋아요/댓글 수·무한 스크롤)을 구현했습니다.
- 하단 탭독 순서를 `홈 → 음악 → 구독 → 검색`으로 변경하고, 음악 탭 아이콘을 음표 아이콘(`Icons.music_note_outlined` / `Icons.music_note_rounded`)으로 교체했습니다.
- 구독 탭에서 채널을 선택했을 때 상단 선택 채널 행의 우측 `>` 아이콘을 제거하고 `구독 취소` / `구독` 버튼을 배치했습니다.
- 분할 화면 중앙 여백(`split_center_gap`)을 `dp` 대신 물리 픽셀(`px`) 기준으로 변경해 `devicePixelRatio`로 나누어 적용하도록 수정했습니다. 고급 설정의 단위 표시도 `px`(범위 `0..360`)로 변경했습니다. 기존 설정에 저장된 값은 호환 유지되며 재설치는 필요하지 않습니다.
- 영상 플레이어의 설정과 챕터 UI를 하단 시트 카드(`showModalBottomSheet`)에서 중앙 다이얼로그(`showDialog`) 형식으로 변경했습니다.
- 버전은 `0.18.0+38`입니다. `./scripts/check-android.ps1`로 포맷·정적 분석·위젯 테스트 52개·서명된 Release 빌드·패키지 검사를 통과했습니다. 결과물은 `dist/Replica-0.18.0-release.apk`와 `.sha256`(`f696fc208f75d7d2eaf36f261dd6320c905925aa85942bfd07666937c2da6fa4`)입니다.
- 미검증 및 미구현 항목: Fold8·ARM64 실기기의 커버/내부 가로 분할 여백(`px`), 영상 설정/챕터 다이얼로그, 실제 InnerTube 응답 기반 채널 소개·외부 링크·커뮤니티 게시물 및 구독 취소 동작은 미검증입니다. 멤버십 가입은 사용자 요청에 따라 제외했으며 YouTube 결제·멤버십 API가 없어 구현하지 않았습니다. 다음 시작점은 실기기 검증 및 배포 요청 시 `v0.18.0` 게시입니다.

## 0.17.0 배포 결과

- [v0.17.0](https://github.com/tyt0815/Replica/releases/tag/v0.17.0)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `a4d378b397137c83ed9a72c00db11f747215cfe2`, 앱 버전은 `0.17.0+37`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.17.0.md`로 포맷·정적 분석·테스트 52개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.17.0-release.apk`(27,594,523바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `db60f07e02953b42db920dd062820d5d6c6485dd2fe1f0f5daf79f0d3b82b18b`로 일치했습니다.
- Fold8·ARM64 실기기와 실제 로그인 계정의 탭별 채널 스택·분할 화면 비율·앱 내 업데이트 설치는 미검증입니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## Android 0.17.0 탭별 채널 창 스택과 분할 화면 비율 변경

- 채널 페이지를 전역 오버레이에서 탭별 독립 창 스택(`Navigator`)으로 변경했습니다. 홈·검색·구독·음악·내 페이지 각각에서 연 채널은 해당 탭의 스택 위에 쌓이며, 다른 탭으로 이동해도 스택이 유지됩니다.
- 영상 재생창에서 채널 프로필을 누르면 일반 화면에서는 영상을 인앱 PiP로 내리고 현재 탭 위에 채널을 쌓습니다. 분할 화면에서는 영상을 PiP로 내리지 않고 현재 탭 위에 채널을 쌓습니다.
- 분할 화면에서 탐색창 너비를 Galaxy S25 기준인 `360dp`로 고정하고 나머지 너비를 재생창에 배정했습니다. 분할 화면 진입 조건을 `재생창 너비 >= 탐색창 너비(360dp)`로 변경했습니다.
- 버전은 `0.17.0+37`입니다. `./scripts/check-android.ps1`로 포맷·정적 분석·위젯 테스트 52개·서명된 Release 빌드·패키지 검사를 통과했습니다.

## 0.16.0 배포 결과

- [v0.16.0](https://github.com/tyt0815/Replica/releases/tag/v0.16.0)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `b21e0b55c1376f7d142ed048282cac15268ee602`, 앱 버전은 `0.16.0+36`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.16.0.md`로 포맷·정적 분석·테스트 52개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.16.0-release.apk`(27,590,911바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `8e87cb2d6135236336b36b3d87f3bc37b1195ad27d094b42b6e68db27e2f9f2e`로 일치했습니다.
- Fold8·ARM64 실기기와 실제 로그인 계정의 구독 채널 필터·채널 페이지 응답·앱 내 업데이트 설치는 미검증입니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## Android 0.16.0 구독 전체 목록·채널 필터, 상세·댓글 밀도 조정 및 채널 페이지

- 구독 탭 상단 가로 채널 목록 우측 끝에 `전체` 버튼을 추가해 `모든 구독 채널` 화면으로 이동하도록 구현했습니다.
- 구독 탭 상단에서 특정 채널을 선택하면 선택 테두리와 `채널 보기` 행을 표시하고, `ReplicaBackend`의 `channel_latest_videos`로 해당 채널의 최신 영상부터 내림차순 피드를 불러옵니다. 같은 채널을 다시 누르거나 뒤로 가기를 누르면 전체 구독 피드로 돌아옵니다.
- YouTube 분할 화면 스크린샷 비율을 기준으로 영상 상세 화면(제목·메타·채널 행·반응 버튼·댓글 미리보기·추천 영상 간격과 글자·아이콘 크기)과 댓글 패널(헤더·정렬 칩·아바타 26dp/20dp·본문 13sp·반응 버튼·입력창)의 정보 밀도를 높였습니다.
- `ReplicaBackend`에 `channel_page` 작업을 추가하고 [channel_page.dart](apps/replica/lib/ui/channel_page.dart)를 구현했습니다. 구독 탭 상단 필터를 제외한 모든 영상 카드·영상 상세의 채널 프로필과 `모든 구독 채널`·`채널 보기`를 누르면 채널 페이지(배너·아바타·채널명·@핸들·구독자/영상 수·구독 버튼·서버 제공 탭·정렬 칩·동영상/재생목록/채널 목록·무한 스크롤)로 이동합니다.
- 버전은 `0.16.0+36`입니다. 내부 데이터 형식 변경과 재설치는 없습니다. GitHub Release에는 아직 게시하지 않았습니다.
- `./scripts/check-android.ps1`로 포맷·정적 분석·위젯 테스트 52개·서명된 Release 빌드·패키지 검사를 통과했습니다. 결과물은 `dist/Replica-0.16.0-release.apk`와 `.sha256`(`8e87cb2d6135236336b36b3d87f3bc37b1195ad27d094b42b6e68db27e2f9f2e`)입니다.
- 미검증 및 미구현 항목: 실기기(Fold8·ARM64)와 실제 로그인 계정의 구독 채널 필터·채널 페이지 응답은 미검증입니다. `YMusicV4`의 `YtPageHeader`와 `YtFeedItem`은 채널 소개(`채널 소개 ...더보기`), 외부 링크, 멤버십 가입, 커뮤니티 게시물(`게시물` 탭)을 파싱하지 않으므로 해당 항목은 구현하지 않았습니다. 다음 시작점은 실기기 검증 및 배포 요청 시 `v0.16.0` 게시입니다.

## 0.15.0 배포 결과

- [v0.15.0](https://github.com/tyt0815/Replica/releases/tag/v0.15.0)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `d65b0fc612dfd011916a4eb4843ffe1832802e73`, 앱 버전은 `0.15.0+35`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.15.0.md`로 포맷·정적 분석·테스트 51개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.15.0-release.apk`(27,559,067바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `c08765aeabe7aa3b42defd06ee19abaad79559109a61e251fec4ff63560bbf70`로 일치했습니다.
- Fold8·ARM64 실기기와 에뮬레이터의 실제 스트리밍·외부 PiP·로그인 계정 구독 피드·인앱 업데이트 설치는 미검증입니다. 다음 시작점은 해당 실기기·계정 검증입니다.

## Android 0.15.0 외부 PiP, 구독 탭, 화질 설정 및 제스처 애니메이션 개선

- Android 외부 시스템 PiP(`supportsPictureInPicture`, `PictureInPictureParams`, 재생/일시정지 `RemoteAction`, `pipChanged` 채널 연동)를 구현했습니다. 시스템 PiP 진입 시 라이프사이클 일시정지가 재생을 멈추지 않도록 보호합니다.
- 재생 바에 챕터 구간 구분선과 더 두꺼운 트랙을 적용했습니다. 전체화면에서는 컨트롤 UI가 표시될 때만 재생 바를 표시하며, 좌우 여백 16dp·상단 UI 여백과 재생 바 하단 여백 대칭·컴팩트 전체화면 버튼·좌상단 PiP 내리기 버튼 제거·전체화면 좌상단 채널 프로필/제목/채널명 배치를 반영했습니다.
- 영상 상세 화면의 제목·메타데이터·채널·반응·댓글 카드·추천 영상 간격을 이미지 기준으로 넓혔습니다.
- 영상 좌우 연속 탭 탐색을 `+10 >` / `< -10` 오버레이와 2회 10초·3회 20초·4회 30초 누적 이동으로 구현했습니다. 2배속 길게 누르기 진입 임계값을 220ms로 줄이고 `onPointerUp`에서 즉시 복귀하도록 개선했습니다.
- YMusicV4 `extractChannelDetail("/feed/subscriptions")`를 `ReplicaBackend`의 `subscriptions` 작업으로 연결해 구독 탭(상단 가로 스크롤 채널 목록 + 영상 피드)을 구현했습니다. `TrackItem.isLive`와 썸네일 좌하단 라이브 배지, 포인트 레드 외곽선+하단 `라이브` 배지 아바타를 추가했습니다.
- 설정의 `품질` 화면에 모바일 네트워크·Wi-Fi별 기본 동영상 화질(자동, 4K~144p, 기본 1080p)을 추가하고, 선택 화질 미지원 시 내림차순 폴백을 `InlineVideoView`에 구현했습니다. 앱 설정 파일에 `mobile_video_quality`·`wifi_video_quality` 선택 필드를 저장하며 기존 설치는 재설치가 필요하지 않습니다.
- 재생목록 상세(탐색창)의 `detail-back-button`을 복원했습니다.
- `AGENTS.md`에 제스처 진행 중 실시간 애니메이션 지침을 추가하고, 탭독·인앱 PiP·재생창의 반대 방향 슬라이드와 실시간 드래그 전환, 댓글·설명 오버레이 슬라이드(기존 상세 화면 유지, 입력 재빌드 제거, 최상단 스크롤에서만 스와이프 닫기)를 구현했습니다.
- 버전은 `0.15.0+35`입니다. `./scripts/check-android.ps1`의 포맷·정적 분석·테스트 51개·서명된 Release 빌드·패키지 검사를 통과했습니다. 결과물은 `dist/Replica-0.15.0-release.apk`와 `.sha256`(`c08765aeabe7aa3b42defd06ee19abaad79559109a61e251fec4ff63560bbf70`)입니다.
- 미해결 및 미검증 항목: Fold8·ARM64 실기기 및 에뮬레이터의 실제 스트리밍·외부 PiP·실제 로그인 계정의 구독 피드 동작은 미검증입니다. 또한 2배속 전환 시 YMusicV4 프리빌트 네이티브 엔진(`libmseffmpegjni.so`)의 오디오 링버퍼(400ms+) 드레인 지연은 고정 서브모듈 범위 밖이므로 변경하지 않았습니다. 다음 시작점은 실기기·로그인 계정 검증입니다.

## 0.14.2 배포 결과

- [v0.14.2](https://github.com/tyt0815/Replica/releases/tag/v0.14.2)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `90f00afd756f4d03d44e84bf3959d125462d3627`, 앱 버전은 `0.14.2+34`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.14.2.md`로 포맷·정적 분석·테스트 48개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.14.2-release.apk`(27,518,139바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `561545812ba09854384434fee4377c405fb786ee73a79a62ae151c1d39f455db`로 일치했습니다.
- Android 15 x86_64 에뮬레이터의 공개 0.14.1에서 새 버전 안내·취소 후 기존 앱 사용·재확인·다운로드·Android Update·설치 완료·실행을 확인했습니다. 설치된 패키지는 0.14.2, 빌드 번호 34이며 설정에서 현재 최신 버전 v0.14.2 표시를 확인했습니다. 검증용 에뮬레이터는 종료했습니다.
- Fold8·ARM64 실기기와 실제 계정의 구독 취소 작업은 미검증입니다. 다음 시작점은 해당 실기기·계정 검증입니다. 필수 요청 중 구현 부재로 제외한 항목은 없습니다.

## Android 0.14.2 재생 바와 영상 정보 간격 보완

- 재생 바의 30dp 터치 영역과 트랙 중심을 일치시켰습니다. 일반 화면은 영상·설명 경계 위아래 각 15dp에 같은 Slider를 배치합니다. 손잡이 지름은 기존 12dp로 유지하며 숨겨진 상태에서도 위·아래 가장자리에서 탐색할 수 있습니다.
- 제목은 클릭 동작 없는 텍스트입니다. 설명은 더보기 버튼으로 엽니다. 제목 상단 여백·줄 높이와 메타데이터·채널 행 높이, 반응·댓글 사이 여백을 줄였습니다.
- 전체화면 재생 바 중심은 화면 하단에서 36dp 위에 둡니다. 시간·챕터·전체화면 버튼 행은 바와 가까이 배치했습니다. 일반 화면의 하단 버튼도 9dp 내렸습니다. 재생 바 아래 여백과 버튼 행·바 사이 간격을 따로 조절합니다.
- 영상 버튼 배경 불투명도를 28%와 기존 54%의 중간인 41%로 조정했습니다. 상단 그라데이션 높이는 일반 화면 68dp·전체화면 76dp로 제한했습니다.
- 구독 중인 버튼은 `구독 취소` 문구와 회색 계열 배경으로 표시합니다. 음악·영상 전체 재생창의 좌우 스와이프 전환과 회전 애니메이션을 제거했습니다. 명시적인 재생창·PiP 열기와 미니 플레이어 위치 교대는 유지합니다.
- 버전은 `0.14.2+34`입니다. 내부 데이터 형식 변경과 재설치는 없습니다. 게시 결과는 이 문서 상단에 기록했습니다.
- `scripts/check-android.ps1`의 포맷·정적 분석·테스트 48개·서명된 Release 빌드·패키지 검사를 통과했습니다. Slider 높이 30dp·트랙 중심 일치·상하 14dp 탐색, 영상·설명 경계 일치, 제목 클릭 제거·상세 버튼 유지·정보 행 간격·음악과 영상 재생창의 좌우 제스처 무동작을 검증합니다. 결과물은 `dist/Replica-0.14.2-release.apk`와 해당 `.sha256`이며 APK SHA-256은 `561545812ba09854384434fee4377c405fb786ee73a79a62ae151c1d39f455db`입니다.
- Android 15 x86_64 에뮬레이터에 Release APK를 덮어 설치했습니다. 실제 스트리밍에서 제목 클릭 무동작·더보기 설명 패널·압축된 정보 행·좌우로 밀어도 영상창 유지·바 아래 터치로 1:36 이동·손잡이 크기·전체화면 하단 여백과 상단 그라데이션을 확인했습니다. 360×840·840×360·710×840·840×710과 라이트·다크 화면도 확인했습니다. 검증용 에뮬레이터는 종료했습니다.
- Fold8·ARM64 실기기와 실제 로그인 계정의 구독 취소 작업은 미검증입니다. 구독 취소 문구와 상태 전환은 테스트 응답으로 확인했습니다. 다음 시작점은 실기기 확인이며 구현 부재로 제외한 요청 항목은 없습니다.

## 0.14.1 배포 결과

- [v0.14.1](https://github.com/tyt0815/Replica/releases/tag/v0.14.1)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `b77d77bb0f737fa67603fbd3c3994e021c528352`, 앱 버전은 `0.14.1+33`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.14.1.md`로 포맷·정적 분석·테스트 48개·Release 빌드·서명·패키지 검사·태그와 릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. 최종 스크립트 종료 코드는 0입니다.
- 첨부물은 `Replica-0.14.1-release.apk`(27,545,627바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `38728d11fe792bb3e2e231387cb8ea4e669ea2cadc8d0f1af19f563a5e2f7a71`로 일치했습니다.
- Android 15 x86_64 에뮬레이터의 공개 0.14.0에서 새 버전 안내·취소 후 기존 앱 사용·재확인·다운로드·Android Update·설치 완료·실행을 확인했습니다. 설치된 패키지는 0.14.1, 빌드 번호 33이며 설정에서 현재 최신 버전 v0.14.1 표시를 확인했습니다. 검증용 에뮬레이터는 종료했습니다.
- Fold8·ARM64 실기기와 실제 접기·펼치기는 미검증입니다. 다음 시작점은 해당 실기기 검증입니다. 필수 요청 중 구현 부재로 제외한 항목은 없습니다.

## Android 0.14.1 영상 UI 간격과 제어 보완

- 더보기는 조회수·상대 게시 시기·태그 바로 뒤에 배치했습니다. 공간이 부족하면 앞 텍스트를 말줄임하고 더보기는 유지합니다. 조회수는 `조회수 13.5만` 순서로 표시하고 원본 게시일은 탐색 카드와 같은 상대 시기로 변환합니다.
- 구독 버튼은 채널 행 오른쪽 끝에 고정했습니다. 세로 영상 메뉴와 중앙 다음 영상 버튼을 제거하고 추천 영상의 좌우 여백을 제거했습니다.
- 영상 재생 버튼은 외곽선을 없애고 배경 불투명도를 28%로 낮췄습니다. 상단에 검은색 투명 그라데이션을 넣고 시간·챕터·전체화면 버튼에는 같은 투명도인 둥근 배경을 적용했습니다.
- 전체화면의 SafeArea·16:9 외부 제약을 제거했습니다. 네이티브 영상은 원본 비율로 맞추고 컨트롤은 화면 전체를 기준으로 배치합니다. 전체화면 좌우 여백은 36dp, 하단 시간 행 여백은 51dp입니다. Android 컷아웃 영역까지 사용하며 종료하면 이전 컷아웃·방향 설정으로 복원합니다.
- 영상 하단 경계의 재생 바는 항상 표시하며 컨트롤을 숨겨도 24dp 높이의 탐색 터치 영역을 유지합니다. 원형 손잡이는 영상 컨트롤을 표시할 때만 보입니다.
- 다음 영상 자동재생 선택은 기존 앱 설정 파일의 `video_autoplay`에 저장하고 시작 시 복원합니다. 이전 설치에 이 값이 없으면 기존 기본값인 켜짐을 사용합니다. 기존 데이터와 설정은 유지하며 재설치가 필요하지 않습니다.
- 버전은 `0.14.1+33`입니다. 게시 결과는 이 문서 상단에 기록했습니다.
- `scripts/check-android.ps1`의 포맷·정적 분석·테스트 48개·서명된 Release 빌드·패키지 검사를 통과했습니다. 자동재생 설정의 실제 파일 저장 후 앱 위젯 재생성, 조회수·상대 날짜, 숨겨진 컨트롤 상태의 탐색과 손잡이 표시를 회귀 검증합니다. 결과물은 `dist/Replica-0.14.1-release.apk`와 해당 `.sha256`입니다. APK SHA-256은 `38728d11fe792bb3e2e231387cb8ea4e669ea2cadc8d0f1af19f563a5e2f7a71`입니다.
- Android 15 x86_64 에뮬레이터에 Release를 덮어 설치했습니다. 실제 스트리밍에서 조회수·상대 시기·태그 말줄임·더보기·오른쪽 구독 버튼·추천 썸네일 너비를 확인했습니다. 360×840·840×360·710×840·840×710과 라이트·다크를 확인했습니다. 모의 컷아웃을 켠 전체화면에서 영상 비율을 유지하고 컨트롤은 화면 좌우 36dp 기준으로 배치되는 것을 확인했습니다.
- 컨트롤이 숨겨진 상태에서 재생 바를 눌러 0:53에서 1:36으로 이동했고 손잡이는 컨트롤을 다시 표시할 때만 나타났습니다. 자동재생을 끈 뒤 앱 프로세스를 종료하고 다시 실행해 영상을 열었을 때 꺼짐 상태를 확인했습니다. 위·아래 스와이프 전체화면 전환도 확인했습니다. 검증용 에뮬레이터는 종료했습니다.
- Fold8·ARM64 실기기의 컷아웃과 실제 접기·펼치기는 미검증입니다. 다음 시작점은 실기기 확인이며 필수 요청 중 구현 부재로 제외한 항목은 없습니다.

## 0.14.0 배포 결과

- [v0.14.0](https://github.com/tyt0815/Replica/releases/tag/v0.14.0)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `9177a4e8e7a66f097dc6f5a23ddf0b44712caef3`, 앱 버전은 `0.14.0+32`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.14.0.md`로 포맷·정적 분석·테스트 45개·Release 빌드·서명·패키지 검사·태그 게시·릴리스 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다. PowerShell 내부 리디렉션에서 Flutter 경고가 오류로 처리된 첫 호출은 게시 전에 중단됐으며, 외부 셸 리디렉션으로 다시 실행한 최종 스크립트는 종료 코드 0으로 완료했습니다.
- 첨부물은 `Replica-0.14.0-release.apk`(27,516,199바이트)와 해당 `.sha256`입니다. 게시 후 내려받은 APK의 SHA-256은 `8597534c0ce09ea723521c811c3df78932096e49523549d5a13551ef399ffb36`으로 일치했습니다.
- Android 15 x86_64 에뮬레이터의 공개 0.13.1에서 업데이트 안내·취소 후 기존 앱 사용·재확인·다운로드·Android Update·설치 완료·실행을 확인했습니다. 설치된 패키지는 0.14.0, 빌드 번호 32이며 설정에서 현재 최신 버전 v0.14.0 표시를 확인했습니다. 검증용 에뮬레이터를 종료했습니다.
- Fold8·ARM64 실기기와 실제 로그인 계정의 쓰기 작업은 미검증입니다. 다음 시작점은 해당 실기기·계정 검증입니다. 필수 요청 중 구현 부재로 제외한 항목은 없습니다.

## Android 0.14.0 영상 재생 화면 개편

- 사용자 이미지 6장을 기준으로 일반·전체화면 영상 제어, 설정 카드, 설명 패널과 댓글 패널을 구현했습니다. REA CLI로 사용자 제공 YouTube APK의 인벤토리를 분석하고 SDK로 48dp 설정 행·24dp 아이콘·8dp 여백·12dp 모서리·댓글 패널 리소스를 확인했습니다. 근거와 정적 분석 한계는 `docs/investigations/youtube-video-ui.md`에 기록했습니다. 이미지 자동 분석 전용 REA 도구는 현 CLI에서 확인되지 않았고 JADX 공급자가 없어 클래스 디컴파일은 수행하지 않았습니다.
- 영상 위에 앱 내부 PiP로 내리기·다음 영상 자동재생·CC·설정, 재생/일시정지·다음 영상, 재생 시간·챕터·전체화면·탐색 바를 배치했습니다. 위로 밀면 전체화면, 전체화면에서 아래로 밀면 해제합니다. 전체화면 진입은 가로 방향을 사용하고 종료 시 이전 방향 설정을 복원합니다. 좌우 두 번 누르기는 10초 탐색입니다.
- 길게 누르는 동안만 임시 2배속을 적용하고 손을 떼거나 취소·화면 전환하면 원래 속도를 복원합니다. 임시 속도는 저장된 설정을 변경하지 않으므로 다음 영상으로 넘어가도 2배속이 남지 않습니다.
- 네이티브 재생 상태의 진행 시간·버퍼·완료·실제 화질·자막 언어·자막 문장을 Flutter에 연결했습니다. 설정 카드는 영상이 실제 제공하는 최대 2160p까지의 화질, 0.25~2배속, 자막 끄기·언어 선택을 제공합니다. 자막은 영상 위에 출력합니다. 기존 YMusic 플레이어와 재사용 수명주기를 유지합니다.
- 제목·조회수·게시 시기·태그·채널·구독자 수, 구독/구독 해제, 좋아요/싫어요·공유·YouTube 재생목록 저장, 댓글 미리보기·추천 영상을 배치했습니다. 저장은 YMusic의 기존 `playlistTargets`로 실제 저장 가능한 계정 목록만 표시하며 `.rm`으로 제한하지 않습니다. 구독·반응·댓글 쓰기 등은 엔진이 제공한 권한·토큰이 있을 때만 활성화합니다.
- 더보기와 댓글은 영상 아래 영역에서 열리며 영상은 계속 표시됩니다. 설명·댓글의 `0:21`·`1:02:03`은 실제 탐색 명령으로 연결합니다. 설명 통계에 원본 게시일이 있으면 월일·연도를 표시합니다. 댓글은 실제 정렬 토큰으로 전환하고 답글은 같은 패널 안에 확장·접기·다음 페이지로 표시합니다. 댓글·답글 작성과 반응을 기존 YMusic API에 연결했습니다. 지연 응답·중복·순환 페이지 토큰·정렬 실패 재시도를 처리합니다.
- 영상 진행 상태와 설명·댓글 콘텐츠 알림을 분리해 시간 업데이트마다 댓글 전체를 다시 만들지 않습니다. 키보드가 열리면 영상 높이와 패널 영역을 조정하고, 뒤로 가기는 열린 패널부터 닫습니다.
- 버전은 `0.14.0+32`입니다. 내부 데이터 형식 변경과 재설치는 없습니다. 게시 결과는 이 문서 상단에 기록했습니다. 실기기와 실제 계정의 쓰기 작업 검증 결과는 별도로 기록합니다.
- `scripts/check-android.ps1`의 포맷·정적 분석·Flutter 테스트 45개·Release 빌드·서명·패키지 검사를 완료했습니다. 백엔드 단위 테스트와 Android Release Kotlin 컴파일도 통과했습니다. 결과물은 `dist/Replica-0.14.0-release.apk`와 해당 `.sha256`이며 SHA-256은 `8597534c0ce09ea723521c811c3df78932096e49523549d5a13551ef399ffb36`입니다. 외부 PowerShell 호출의 경고 스트림 때문에 반환 코드는 1이었지만 로그의 테스트·빌드 완료와 스크립트 마지막 패키지·서명 검사 이후 생성한 APK·체크섬을 확인했습니다.
- Android 15 x86_64 에뮬레이터에서 기존 설치 위에 Release APK를 설치했습니다. 실제 영상 스트리밍·2160p 선택·1.5배속·길게 누르는 동안 2배속과 해제 후 1.5배속 복원·영어 자막 출력·설명·댓글과 답글 확장·가로 전체화면 진입/해제를 확인했습니다. 재생 완료 후 다음 추천 영상으로 자동 전환되는 것도 관찰했습니다. 이 검증은 기기 스피커의 실제 오디오 청취나 4K 실기기 디코더 성능 검증을 포함하지 않습니다.
- 에뮬레이터 360×840·840×360·710×840·840×710에서 댓글 패널 유지와 레이아웃을 확인했습니다. 패널·답글 펼침·입력 초안·스크롤은 재생 세션에서 보존합니다. 낮은 가로 화면은 영상과 패널을 좌우에 배치해 댓글 공간을 확보했습니다. 최종 Release의 가로 댓글 화면과 라이트·다크 전환을 확인했습니다. 실제 Fold8의 접기·펼치기와 ARM64는 미검증입니다.
- 실제 로그인 계정의 구독·반응·댓글/답글 작성·재생목록 저장은 미검증이며 테스트 응답과 기존 엔진 연결로 확인했습니다. 다음 시작점은 Fold8과 로그인 계정 검증입니다. 이미지에 보이는 Cast·잠금 화면·AI 질문/요약은 사용자 필수 목록에 없고 이번 연결 범위에 포함하지 않았습니다. 요청한 필수 항목 중 기존 엔진 부재로 제외한 것은 없습니다.

## 0.13.1 배포 결과

- [v0.13.1](https://github.com/tyt0815/Replica/releases/tag/v0.13.1)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `9b656ca831718c8a1fa53bc8717b0aa91d5479f0`, 앱 버전은 `0.13.1+31`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.13.1.md`로 정적 분석·위젯 테스트 26개·서명된 Release 빌드·패키지 검사·게시 전후 첨부물 다운로드 검증을 완료했습니다. 첨부물은 `Replica-0.13.1-release.apk`(27,180,955바이트)와 해당 `.sha256`입니다. APK SHA-256은 `564216899c5086737096afc49da8f4fe2d991247473768d20e2c7244ca99d1b2`입니다.
- Android 15 x86_64 에뮬레이터의 0.13.0에서 업데이트 확인·취소 후 기존 설정 화면·다시 확인 후 다운로드·Android Update·설치 완료·실행을 확인했습니다. 설치 후 앱 정보의 버전은 0.13.1이며 최신 버전 확인에서도 v0.13.1을 표시했습니다. 검증용 에뮬레이터는 종료합니다.
- 실제 사용자 계정의 홈 응답과 Fold8·ARM64 실기기는 미검증입니다. 누락된 조회수 형식은 모의 홈 응답으로 재현하고 수정했습니다. 사용자에게 패치 적용 후 홈 화면 확인이 필요하며 계속 누락되면 실제 표시 문구나 화면 캡처로 원인을 추가 확인해야 합니다. 구현 부재로 제외한 요청 항목은 없습니다.

## Android 0.13.1 홈 조회수 아이콘 누락 수정

- 홈에서 아이콘이 보이지 않는다는 사용자 보고에 따라 조회수 인식 조건을 확인했습니다. `33만`·`1.2M`처럼 라벨 없는 숫자와 `조회수 1.2천회`는 기존 코드에서 조회수로 인식되지 않아 아이콘이 빠지는 경로를 재현했습니다. 이 형식을 지원하며 라벨 없는 숫자 인식은 피드 메타데이터에만 허용합니다. 숫자로 된 채널명에는 적용하지 않습니다.
- 홈 테스트의 첫 영상 응답을 `33만 · 15시간 전`으로 바꿔 조회수 아이콘을 확인했습니다. 기존 영어 조회수·게시 시간과 한국어 천 단위·단위만 있는 조회수·숫자 채널명 보존을 함께 검증합니다. 사용자 기기의 실제 홈 응답 원문은 확보하지 못했으므로 같은 원인인지는 기기에서 추가 확인이 필요합니다.
- 버전은 `0.13.1+31`입니다. 내부 데이터 형식 변경과 재설치는 없습니다. 기존 요청 범위의 표시 오류를 패치 릴리스로 배포합니다.
- `./scripts/check-android.ps1`의 포맷·정적 분석·위젯 테스트 26개·Release 빌드·서명·패키지 검사를 통과했습니다. 형식 누락은 모의 홈 응답으로 검증했으며 실제 사용자 계정의 홈 화면은 미검증입니다.

## 0.13.0 배포 결과

- [v0.13.0](https://github.com/tyt0815/Replica/releases/tag/v0.13.0)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `a9b87ca2932bab68a0363ac6119d38e25904eaab`, 앱 버전은 `0.13.0+30`입니다. 음악 탭 이름·인기 음악·계정 재생목록 원래 이름·영상 조회수 삼각형을 포함합니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.13.0.md`가 포맷·정적 분석·위젯 테스트 26개·배포 서명·Release 빌드·패키지 검사·태그 게시·릴리스 게시를 완료했습니다. 게시 전후 첨부물을 내려받아 APK와 체크섬을 대조했습니다.
- 첨부물은 `Replica-0.13.0-release.apk`(27,180,071바이트)와 해당 `.sha256`입니다. APK SHA-256은 `f5318cba8359738450cafe44a773eed80713239a61761f024993f40e98a9da54`입니다.
- Android 15 x86_64 에뮬레이터의 공개 0.12.0에서 업데이트 확인으로 v0.13.0 안내, 취소 후 기존 앱 사용, 재확인 후 APK 다운로드·검증, Android Update 선택과 설치 완료를 확인했습니다. 업데이트한 앱 실행과 설정의 최신 버전 확인 결과도 확인했습니다. 검증용 에뮬레이터는 종료합니다.
- Fold8·ARM64 실기기의 접기·펼치기와 실제 로그인 계정의 전체 재생목록 응답은 미검증입니다. 다음 시작점은 해당 실기기 확인입니다. 구현 부재로 제외한 요청 항목은 없습니다.

## Android 0.13.0 인기 음악 연결

- 영상 탐색 카드의 조회수 앞에 오른쪽을 향한 테두리 삼각형 아이콘을 표시합니다. 홈·검색·추천 등 공통 영상 카드에 적용하며 조회수와 게시 시간의 구분점 공백 유무를 모두 처리합니다. 접근성 읽기에서는 조회수 문구를 사용합니다. 미게시 `0.13.0+30`에 포함합니다.
- 삼각형과 조회수를 같은 묶음으로 배치해 긴 채널명 다음에서 줄이 바뀌어도 떨어지지 않게 했습니다. 변경 후 `./scripts/check-android.ps1`의 포맷·정적 분석·위젯 테스트 26개·Release 빌드·서명·패키지 검사를 통과했습니다. Android 15 x86_64 에뮬레이터에서 실제 piano 검색 결과의 조회수 아이콘·줄바꿈·라이트/다크를 확인했고 360×840·840×360·710×840·840×710에서 표시와 스크롤을 확인했습니다. Fold8 실기기는 미검증입니다.
- 음악 탭의 음악 재생목록 아래에 인기 음악을 배치했습니다. 고정된 YMusic의 `extractTrendingMusicFeed`를 호출하며 YouTube 음악 페이지의 섹션·항목 순서와 제목을 유지합니다. 섹션별 가로 카드에 재생목록과 노래를 표시합니다. 기존 음악 재생목록의 추가 버튼·스크롤·상세 화면은 유지합니다.
- 인기 재생목록은 음악 탭 위에 별도 상세 화면을 쌓습니다. 기존 `extractPlaylistDetail`에 원본 URL을 그대로 전달하고 다음 페이지를 불러옵니다. 중복 곡과 반복 페이지 토큰을 처리하고 화면을 닫거나 다른 목록을 열면 이전 요청의 지연 응답을 무시합니다. 계정 로그인은 요구하지 않습니다.
- 노래는 기존 음악 플레이어·다운로드 관리자를 사용합니다. 저장된 원본 음원 우선 재생, 미저장 곡 다운로드, 재생 대기열, 상세 곡 메뉴를 연결했습니다. 인기 목록을 음악 보관함이나 계정에 자동으로 추가하지 않습니다.
- 새로고침은 기존 음악 보관함 갱신과 인기 음악의 강제 갱신을 함께 실행합니다. 로딩·빈 목록·실패 후 재시도를 표시하고 YMusic이 오래된 캐시를 반환하면 안내합니다. 엔진이 지원하지 않는 항목 종류는 제외합니다.
- 버전은 `0.13.0+30`입니다. 미게시 0.12.1의 계정 재생목록 이름 보존과 음악 탭 이름 변경을 포함합니다. 내부 데이터 형식 변경과 재설치는 없습니다. 사용자 요청으로 `scripts/release-android.ps1 -NotesFile docs/releases/0.13.0.md`를 실행하며 게시 결과는 문서 상단에 기록합니다.
- `./scripts/check-android.ps1`의 포맷·정적 분석·위젯 테스트 26개·배포 서명·Release 빌드·패키지 검사를 통과했습니다. 추가 테스트는 실패 후 재시도·강제 갱신 인자·원본 URL·미로그인 목록 조회·다음 페이지와 반복 토큰 종료·로컬 음원 우선 재생·새 음원 다운로드·음악 플레이어 연결·네 가지 화면 크기를 확인합니다.
- Android 15 x86_64 에뮬레이터의 기존 설치 위에 최종 Release APK를 설치했습니다. 실제 인기 음악의 K-HITLIST·BEAT ON·한국 차트·이번주 베스트와 곡 카드를 확인했습니다. K-HITLIST의 GiiiRIP 재생 후 목록 화면 복귀, 이번주 베스트의 TAEYEON ‘Unspecial’ 카드 선택과 다운로드·음악 재생을 확인했습니다. 48kHz 활성 오디오 출력과 세션 345, 네 가지 화면 크기 전환 후 같은 곡·재생 위치 유지, 일시정지 후 PAUSED 및 오디오 트랙 비활성을 확인했습니다.
- 화면 크기는 360×840·840×360·710×840·840×710을 사용했습니다. 밝은·어두운 테마에서도 인기 음악 카드와 제목·설명을 확인했습니다. 실제 Fold8·ARM64 기기의 접기·펼치기는 미검증입니다. 다음 시작점은 실기기 확인과 배포 요청 시 릴리스 게시입니다. 기존 YMusic API 범위에서 구현했으며 구현 부재로 제외한 요청 항목은 없습니다.

## Android 0.12.1 계정 재생목록 이름 보존

- 보관함 탭 이름과 첫 화면 제목을 `음악`으로 변경했습니다. 탭 접근성 이름에도 같은 문구를 적용했습니다. 미게시 `0.12.1+29`에 함께 포함합니다.
- 이름 변경 후 `./scripts/check-android.ps1`의 포맷·정적 분석·위젯 테스트 25개·Release 빌드·서명·패키지 검사를 다시 통과했습니다. Android 15 x86_64 에뮬레이터에 설치하고 화면 제목과 하단 탭의 `음악` 표시를 UI 계층에서 확인했습니다.
- 내 페이지의 YouTube 재생목록 카드와 상세 화면 제목에서 `.rm` 및 기타 이름 부분을 숨기지 않고 서버가 반환한 원래 제목을 표시합니다. 음악 보관함의 표시 규칙은 그대로 유지합니다.
- 버전은 `0.12.1+29`입니다. 내부 데이터 형식 변경은 없으며 재설치는 필요하지 않습니다. GitHub Release에는 게시하지 않았습니다.
- 계정 목록 위젯 테스트를 원래 이름 `Account Music.rm`이 표시되는지 확인하도록 수정했습니다. 실제 로그인 계정과 Fold8·ARM64 실기기 검증은 남아 있습니다.
- `./scripts/check-android.ps1`의 포맷·정적 분석·위젯 테스트 25개·서명된 Release 빌드·패키지 검사를 통과했습니다. Android 15 x86_64 에뮬레이터에 기존 0.12.0 위로 설치하고 보관함 첫 화면 실행을 확인했습니다. 이름 표시는 모의 계정 응답으로 검증했습니다. 관련 구현 부재로 제외한 요청 항목은 없습니다.

## 0.12.0 배포 결과

- [v0.12.0](https://github.com/tyt0815/Replica/releases/tag/v0.12.0)을 최신 정식 릴리스로 게시했습니다. 태그 커밋은 `4a8c6e902a3b4a54f69961107e7b391d32485f4a`, 앱 버전은 `0.12.0+28`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.12.0.md`로 포맷·정적 분석·위젯 테스트 25개·Release 빌드·배포 서명·패키지 검사를 통과했습니다. 게시 전후 첨부물을 내려받아 APK와 체크섬을 대조했습니다.
- 첨부물은 `Replica-0.12.0-release.apk`(27,154,963바이트)와 해당 `.sha256`입니다. APK SHA-256은 `9e0c4e4d81cac92176775522989995f184513268bae7ee2494dd305ba3ca2dce`입니다.
- Android 15 x86_64 에뮬레이터의 0.11.0에서 설정 → 업데이트 확인으로 새 버전 v0.12.0 안내를 확인했습니다. 취소 후 기존 설정 화면 사용, 재확인 → APK 다운로드·검증 → 설치 권한 허용 → Android 설치 화면의 Update → 설치 완료·실행을 확인했습니다. 업데이트 후 테마와 저장된 음악 표시가 유지됐고 내 페이지 → 설정 → 앱 정보 → 업데이트 확인에서 `현재 최신 버전(v0.12.0)을 사용 중입니다.`를 확인했습니다.
- 실제 로그인 계정 응답과 Fold8·ARM64 실기기는 미검증입니다. 다음 확인 대상은 실제 계정의 전체 재생목록·시청 기록과 접기·펼치기입니다. 요청한 기능 중 기존 구현 부재로 제외한 항목은 없습니다.

## Android 0.12.0 내 페이지·설정 구성

- 내 페이지 설정 버튼은 보관함의 추가 버튼과 같은 원형 UI를 사용하며 스크롤해도 우측 상단에 유지됩니다. 프로필과 제목은 목록과 함께 스크롤합니다. 로그아웃은 프로필 이름·ID 옆으로 옮겼고 설정의 계정 동기화 버튼은 제거했습니다. 음악 보관함의 자동 동기화는 유지합니다.
- 설정 첫 화면은 앱 정보·디스플레이·저장소 관리·고급 버튼입니다. 각 버튼은 내 페이지 Navigator에 상세 화면을 쌓습니다. 상세 설정은 아이콘·이름·현재 값으로 표시하며 그룹 박스와 구분선을 제거했습니다. 기존 업데이트·오류 로그·테마·저장소·고급 설정 기능을 유지합니다.
- 내 페이지 재생목록은 YMusic의 기존 `extractChannelDetail("/feed/playlists")`로 계정 목록을 조회합니다. 일반 목록과 `.rm` 목록을 모두 표시하며 페이지 토큰으로 계속 불러옵니다. 음악 보관함의 `.rm` 필터와 음악 다운로드 흐름은 유지합니다. 목록 선택은 기존 `extractPlaylistDetail`로 영상 목록을 열고 영상 스트리밍에 연결합니다.
- 재생목록 카드는 너비의 42%를 쓰는 16:9 썸네일, 겹친 상단 장식, 우측 제목·설명·메뉴, 썸네일 위 목록 배지로 구성했습니다. 고급 설정의 모서리 값을 공통 적용합니다. 계정 목록은 로컬에 저장하지 않으며 로그아웃 시 초기화하고 이전 요청의 지연 응답을 차단합니다.
- 버전은 `0.12.0+28`입니다. 내부 저장 형식 변경과 재설치는 없습니다. 실제 로그인 계정 응답과 Fold8·ARM64 실기기는 미검증입니다. 계정 목록·페이징·중복 제거·영상 연결·로그아웃 경합은 테스트 응답으로 확인했습니다.
- `./scripts/check-android.ps1`의 포맷·정적 분석·위젯 테스트 25개·Release 빌드·서명·패키지 검사를 통과했습니다. 테마 확인·취소, 저장소 설정, 오류 로그, 설정 화면 스택, 고정 버튼과 Fold 화면 크기 변경도 포함합니다. 결과물은 `dist/Replica-0.12.0-release.apk`와 해당 `.sha256`입니다.
- Android 15 x86_64 에뮬레이터의 기존 0.11.0 위에 Release APK를 설치했습니다. 앱 정보·디스플레이·저장소 상세 화면과 뒤로 가기, 실제 테마 변경, 박스 없는 목록을 확인했습니다. 360×840·840×360·710×840·840×710에서 설정 화면을 확인했고, 낮은 가로 화면에서 스크롤해 고급 버튼에 접근했습니다. 네 가지 크기는 에뮬레이터 대체 검증이며 실제 접기·펼치기나 로그인 계정의 목록 조회를 검증한 것은 아닙니다.
- 사용자 요청으로 `scripts/release-android.ps1 -NotesFile docs/releases/0.12.0.md`를 사용해 배포합니다. 게시 결과는 이 문서 상단에 기록합니다. 기존 YMusic API 범위에서 구현했으며 별도 YouTube 네트워크 API는 추가하지 않았습니다.

## 0.11.0 재게시 결과

- 사용자 요청대로 최초 릴리스·태그를 내린 뒤 [v0.11.0](https://github.com/tyt0815/Replica/releases/tag/v0.11.0)을 재게시했습니다. 새 태그 커밋은 `b13a5a32ab9660162ef580bf45daa11c5dc26a28`, 앱 버전은 `0.11.0+27`입니다. 아래 최초 배포 결과의 커밋·체크섬은 철회된 빌드의 이력입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.11.0.md`가 정적 분석·위젯 테스트 24개·Release 빌드·서명 및 패키지 검사·태그 게시·게시 전후 첨부물 다운로드 검증을 완료했습니다.
- 첨부물은 `Replica-0.11.0-release.apk`(27,134,967바이트)와 해당 `.sha256`입니다. 내려받은 APK의 SHA-256은 `d662210da0610f0f0c928a8a276af0ff3f9740f14c23868aa25c871d28e17155`로 일치했습니다.
- Android 15 x86_64 에뮬레이터에서 이전 `0.11.0+26` 위에 `+27` 설치, 미로그인 안내와 시청 기록 더보기 화면, 최종 APK 실행 및 설정의 최신 버전 v0.11.0 표시를 확인했습니다. 로그인 계정의 기록·페이징·실패·로그아웃 경합은 테스트 응답으로 확인했으며 실제 계정 조회는 미검증입니다.

## 0.11.0 계정 시청 기록 수정

- 사용자 명시 요청으로 최초 v0.11.0 릴리스와 원격 태그를 삭제했습니다. 버전명은 0.11.0으로 유지하고 빌드 번호를 26에서 27로 올려 재게시합니다. 이전에 기존 API가 없다고 판단한 내용은 잘못됐으며, YMusic의 기존 `extractChannelDetail("/feed/history")`가 계정 시청 기록을 지원합니다.
- 내 페이지 기록을 YouTube 계정 조회 결과로 교체했습니다. 기록 선택은 영상 스트리밍으로 연결하고, 더보기는 내 페이지 위의 시청 기록 화면에서 다음 페이지를 불러옵니다. 내 페이지와 전체 목록에서 새로고침을 지원합니다. 보관함의 기기 음악 기록은 그대로 보존합니다.
- 로그인 전에는 요청하지 않고 로그인 안내를 표시합니다. 실패·빈 기록은 각각 표시하며 음악 기록으로 대체하지 않습니다. 로그인·로그아웃 때 피드를 초기화해 이전 계정의 지연 응답이 나타나지 않도록 했습니다. 계정 시청 기록은 로컬 파일에 저장하지 않습니다.
- 정적 분석과 위젯 테스트 24개를 확인했습니다. 계정 기록 응답·페이지 토큰·인증 세션 전달·스트리밍 선택·실패 후 재시도·미로그인·로그아웃 후 늦은 응답 차단을 모의 응답으로 검증했습니다. 실제 로그인 계정의 서버 응답은 미검증입니다.
- `./scripts/check-android.ps1`로 서명된 `0.11.0+27` Release APK를 만들었습니다. Android 15 x86_64 에뮬레이터의 기존 `0.11.0+26` 위에 설치하고 버전명 유지·빌드 번호 27과 미로그인 시청 기록 안내를 확인했습니다.
- 기존 `0.11.0+26`의 앱 내 업데이트 비교는 버전명만 사용하므로 같은 0.11.0 재게시를 알리지 못합니다. 기존 설치자는 새 첨부 APK를 직접 열어 덮어쓰기 설치해야 하며 앱 삭제는 필요하지 않습니다. 설정·보관함 데이터 형식 변경은 없습니다.

## 0.11.0 최초 배포 결과(사용자 요청으로 철회)

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.11.0)를 게시했습니다. 태그 커밋은 `44141b916af6128acc32e9f8dea04221807056b6`입니다. [릴리스 노트](releases/0.11.0.md)
- `scripts/release-android.ps1 -NotesFile docs/releases/0.11.0.md`로 최종 검사, 빌드, 태그 푸시와 게시 전후 첨부물 다운로드 검증을 완료했습니다. 위젯 테스트 23개가 통과했습니다.
- 첨부물은 `Replica-0.11.0-release.apk`(27,130,207바이트)와 `Replica-0.11.0-release.apk.sha256`입니다. 내려받은 APK의 SHA-256은 `d5571e4a6b098467ae4cd4e9c61e88313ee68113771aada4932da1cf979e26ba`로 일치했습니다.
- 기존 별도 에뮬레이터는 다른 인증서의 개발 앱이 설치돼 있어 보존했습니다. 저장소의 무시된 도구 디렉터리에 새 Android 15 x86_64 검증 환경을 만들고, 공개 v0.10.2 APK의 SHA-256을 확인한 뒤 설치했습니다. 알림·APK 설치 권한은 테스트 환경에서 사전 허용했습니다.
- 공개 0.10.2의 업데이트 확인에서 v0.11.0 안내 → 취소 → 0.10.2 유지 → 다시 확인 → APK 다운로드·검증 → Android 설치 화면의 Update 선택 → `0.11.0+26` 설치·실행을 확인했습니다. 이후 내 페이지 → 설정 → 업데이트 확인에서 최신 버전 v0.11.0 표시를 확인했습니다. 새 검증용 에뮬레이터는 종료했습니다.
- Fold8·ARM64 실기기, 실제 계정 프로필·반응·구독과 APK 설치 권한 요청 화면은 미검증입니다. 내 페이지 기록은 기존 기기 음악 기록이며 YouTube 계정 영상 기록은 기존 API 연결이 없어 구현하지 않았습니다.

## Android 0.11.0 내 페이지·재생창 전환

- 설정 탭을 내 페이지로 바꾸고 64dp 프로필 사진, 26sp 닉네임, @ID, 기기 음악 기록 가로 목록과 재생목록 세로 목록을 배치했습니다. 기록 헤더는 보관함의 음악 재생목록 헤더와 공통 컴포넌트를 사용합니다. 원형 설정 버튼은 재생목록 추가 버튼과 같은 UI이며 설정·고급 화면은 내 페이지 위에 쌓입니다.
- 단일·분할 재생창의 좌우 스와이프는 방향과 관계없이 음악·영상창을 교대하고 원근 회전 애니메이션을 사용합니다. 영상 표면은 하나만 유지합니다. 분할 영상의 아래 스와이프 교대는 제거했습니다.
- 음악·영상 재생창의 메뉴를 배경 없는 세로 점으로 변경했습니다. 음악 메뉴의 영상으로 보기는 현재 곡 ID의 스트리밍으로 연결합니다.
- 영상 썸네일 모서리 기본값은 10dp입니다. 고급 설정에서 0~24dp로 조절하며 홈·검색·추천·내 페이지 기록에 적용합니다. 앱 설정에 선택 필드 `thumbnail_radius`가 추가됐습니다. 기존 파일은 기본 10dp로 읽으며 재설치는 필요하지 않습니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 23개, 배포 서명 및 Release APK `0.11.0+26` 검사 통과. 새 테스트에서 프로필, 설정 스택·뒤로, 기록 더보기, 모서리 설정 적용, 음악 메뉴의 영상 스트리밍 연결을 확인했습니다. 네 가지 Fold 화면 크기에서 양방향 스와이프와 같은 영상 표면 유지도 확인했습니다.
- Android 15 x86_64 에뮬레이터에서 0.10.4 위에 설치했습니다. 내 페이지, 설정→고급, 6dp 저장 후 콜드 시작의 값 유지, 음악 메뉴의 영상으로 보기 연결을 확인했습니다. 단일·분할 화면에서 실제 영상 재생 중 창 전환 후 48kHz 출력과 오디오 세션 281 유지를 확인했습니다. 분할 아래 스와이프는 영상창을 유지했습니다. 360×840, 710×840, 840×360, 840×710 크기를 사용했습니다.
- 이전 미배포 0.10.3의 재생 준비 최적화와 0.10.4의 시작 화면 수정도 포함합니다. 실제 로그인 프로필, Fold8·ARM64 실기기 회전·접기·펼치기는 미검증입니다. YouTube 계정 영상 시청 기록은 기존 연결이 없어 새 API를 구현하지 않았으며, 내 페이지 기록은 기존 기기 음악 기록을 사용합니다.

## Android 0.10.4 초기 UI 표시 순서 수정

- 저장된 UI 설정을 읽을 때까지만 Flutter 첫 프레임을 보류해 Android의 기존 빨간 시작 화면을 유지합니다. 설정 적용 후 MaterialApp을 생성하므로 기본 창 위치나 시스템 테마가 먼저 노출되지 않습니다.
- 환경 정보의 로컬 경로 확인 → 앱 설정 복원 → 첫 화면 표시 → 계정 세션·오류 로그·보관함·재생 상태 복원 순서로 변경했습니다. 네트워크 응답, 이미지와 재생 엔진 준비는 첫 화면 표시 조건에 포함하지 않습니다.
- 설정 파일 누락·손상이나 환경 조회 예외는 기본값으로 진행합니다. 초기화 도중 앱이 해제되어도 첫 프레임 보류를 해제합니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 21개, 배포 서명과 Release APK `0.10.4+25` 검사 통과. 새 테스트는 계정 세션 응답을 지연시킨 상태에서 저장된 위치·테마로 첫 UI가 생성되는지, 시간이 지나도 위치가 바뀌지 않는지, 손상된 설정으로도 화면이 열리는지 확인합니다.
- Android 15 x86_64 에뮬레이터의 840×710 크기에서 탐색 왼쪽·음악 오른쪽 설정을 저장하고 덮어쓰기 설치·콜드 시작 후 배치를 확인했습니다. `am start -W` 콜드 시작은 온라인 1,968ms, 비행기 모드 2,227ms였습니다. 단일 측정이며 성능 비교 기준으로 일반화하지 않습니다. 비행기 모드는 검증 후 해제했습니다.
- Fold8 네 가지 화면 상태는 기존 위젯 테스트로 확인했습니다. 실기기의 시작 화면 전환·회전·접기·펼치기와 네 가지 에뮬레이터 크기별 콜드 시작 영상 분석은 미검증입니다. 내부 데이터 형식 변경은 없으며 GitHub Release는 게시하지 않았습니다.

## Android 0.10.3 재생 준비 최적화

- 영상 MSE 플레이어를 앱 시작 시 준비하고 창 사이에서 재사용합니다. 소유권 토큰으로 이전 창의 종료가 새 창의 플레이어를 멈추지 않도록 했습니다. 창을 닫으면 일시정지·중지하고 표면을 분리하며, 60초간 유휴 상태면 플레이어를 해제합니다. 초기화 오류로 복구가 필요한 엔진은 다음 사용 시 재설정합니다.
- 음악의 로컬 플레이어와 다운로드 JS 엔진은 이미 재사용 중입니다. 다운로드 엔진 준비를 앱 시작 시 앞당겼습니다. 기존 mutex로 준비와 다운로드의 중복 초기화를 막습니다. 앱 종료 시 JS 엔진을 닫은 뒤 실행 스레드를 종료합니다.
- `ReplicaVideoTiming` 로그에 창 생성부터 엔진 준비·첫 프레임까지의 시간을 기록합니다. `ReplicaMusicTiming`은 엔진 생성과 준비 시간을 기록합니다. 영상 ID·쿠키는 기록하지 않습니다.
- Android 15 x86_64 에뮬레이터의 같은 검색 결과로 계측했습니다. 변경 전 엔진 준비 3,610/1,880ms, 첫 프레임 9,465/7,522ms였습니다. 변경 후 미리 준비된 엔진의 대기 1ms, 첫 프레임 6,639ms였습니다. 같은 영상 재열기는 준비 0ms·첫 프레임 1,205ms, 다른 영상은 준비 0ms·첫 프레임 2,353ms였습니다. 소수 표본이며 캐시·네트워크 영향이 포함되어 있습니다. 다운로드 처리량 개선을 입증한 측정은 아닙니다.
- 60초 이상 유휴 후 엔진 재생성·영상 출력, PiP 일시정지·재개·닫기 후 오디오 중단, 음악의 48kHz 오디오 출력을 확인했습니다. 360×840, 840×360, 710×840, 840×710 에뮬레이터 크기 전환 중 영상 출력과 오디오 세션 217 유지를 확인했습니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 19개, 배포 서명과 Release APK `0.10.3+24` 검사 통과. 최종 APK를 에뮬레이터에 덮어쓰기 설치했습니다.
- JDK 21과 MinGW 환경에서 `./gradlew.bat :replica-backend:test`도 통과했습니다.
- 음악의 첫 다운로드부터 출력까지의 전후 성능 비교, 실제 오류 후 엔진 복구, Fold8·ARM64 실기기 회전·접기·펼치기는 미검증입니다. 영상 데이터 사전 다운로드와 버퍼 정책 변경은 적용하지 않았습니다. 내부 데이터 형식 변경은 없으며 GitHub Release는 게시하지 않았습니다.

## 0.10.2 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.10.2)를 게시했습니다. 태그 커밋은 `ae50327a90f81d46fc6c89512daf6b8d642ecc43`입니다. 미배포 0.10.1의 헤더 스크롤 수정도 포함합니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.10.2.md`로 최종 검사, 빌드, 태그 푸시, 게시와 게시 전후 첨부물 다운로드 검증을 완료했습니다. 정적 분석과 위젯 테스트 19개가 통과했습니다.
- 첨부물은 `Replica-0.10.2-release.apk`(27,116,587바이트)와 `Replica-0.10.2-release.apk.sha256`입니다. 내려받은 APK의 SHA-256은 `3b084312c7a87c5f4a4083e706b58fccb5de065407383668832f5d8b81143f59`로 일치했습니다.
- Android 15 x86_64 에뮬레이터에서 최종 Release APK 덮어쓰기 설치와 설정 → 업데이트 확인의 `현재 최신 버전(v0.10.2)을 사용 중입니다.` 표시를 확인했습니다.
- Fold8·ARM64 실기기와 이전 공개 버전에서 이번 버전으로의 앱 내 다운로드·취소·설치 검증은 남아 있습니다. 내부 데이터 형식 변경은 없습니다.

## Android 0.10.2 영상창 디자인

- 영상창의 제목·채널·반응·댓글·추천 순서를 유지하고 제목의 크기·굵기·자간을 음악창에 맞췄습니다. 채널은 아바타 옆에 한 번만 표시합니다.
- 음악창 메뉴와 영상창 축소·반응·공유·메뉴·재생·전체화면 버튼이 공통 `PlayerCircleButton`을 사용합니다. 테마 기반 원형 표면과 테두리를 적용하고 영상 위에는 반투명 검은 표면을 사용합니다. 영상창 배경은 기기 테마색이며 프레임 색 추출과 배경 그라데이션은 적용하지 않습니다.
- 반응·공유·메뉴에 이름을 표시합니다. 댓글 카드는 테마 표면색, 20dp 모서리와 16dp 안쪽 여백을 사용합니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 19개, 배포 서명 및 `0.10.2+23` Release APK 검사 통과. 기존 테스트로 전체화면·PiP·좋아요·구독·화면 전환을 확인했습니다.
- Android 15 x86_64 에뮬레이터에서 0.10.1 위에 설치했습니다. 실제 검색 결과 영상의 프레임과 48kHz 오디오 출력, 일시정지·PiP 재개, 영상 메뉴를 확인했습니다. 화면 크기를 360×840, 840×360, 710×840, 840×710으로 바꿔 영상 비율과 배치를 확인했습니다. 밝은 테마와 어두운 테마도 확인했습니다. 오디오 세션 161이 화면 크기 전환 중 유지됐습니다.
- Fold8·ARM64 실기기 회전·접기·펼치기, 로그인 계정의 실제 반응·구독은 미검증입니다. 내부 데이터 형식 변경은 없습니다. GitHub Release는 게시하지 않았습니다. APK와 체크섬은 `dist/Replica-0.10.2-release.apk`와 해당 `.sha256`입니다.

## Android 0.10.1 수정

- 홈·검색·설정·보관함의 탭 헤더를 본문 스크롤 영역에 넣었습니다. 검색 입력창도 검색 결과와 함께 스크롤됩니다. 보관함의 재생목록 추가 버튼은 오른쪽 위에 고정합니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 19개, 배포 서명과 Release APK `0.10.1+22` 검사 통과. 테스트에서 홈·검색·설정·보관함 헤더가 스크롤 후 사라지는 동작과 추가 버튼 위치·클릭을 확인했습니다.
- Android 15 x86_64 에뮬레이터에서 0.10.0 위에 설치했습니다. 360×360 화면에서 보관함 헤더를 스크롤한 뒤 추가 버튼으로 생성창이 열리는 것을 확인했습니다. 360×840에서 설정 헤더가 스크롤 후 사라지는 것을 확인했습니다.
- Fold8 네 가지 화면 상태는 기존 위젯 테스트로 확인했습니다. 해당 크기별 에뮬레이터 조작과 Fold8 실기기 회전·접기·펼치기는 이번 변경에서 미검증입니다.
- 내부 데이터 형식 변경은 없습니다. APK와 체크섬은 `dist/Replica-0.10.1-release.apk`와 해당 `.sha256`입니다. GitHub Release는 게시하지 않았습니다.

## 0.10.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.10.0)를 게시했습니다. 태그 커밋은 `ee3597ae1a0685f3c8e86024494ca7c1346f19b6`입니다.
- `scripts/release-android.ps1 -NotesFile docs/releases/0.10.0.md`가 최종 검사, 빌드, 태그 푸시, 게시와 게시 전후 첨부물 다운로드 검증을 완료했습니다.
- 첨부물은 `Replica-0.10.0-release.apk`(27,113,371바이트)와 `Replica-0.10.0-release.apk.sha256`입니다. 내려받은 APK의 SHA-256은 `d12fe6cbbbce75582cb77a091ea99c72422ab528c24f55600ae80bd7d219bfa2`로 일치했습니다.
- Android 15 에뮬레이터에서 최종 Release APK 덮어쓰기 설치와 설정 → 업데이트 확인의 `현재 최신 버전(v0.10.0)을 사용 중입니다.` 표시를 확인했습니다.
- 이전 공개 버전에서의 앱 내 다운로드·취소·설치, Fold8·ARM64 실기기와 로그인 계정 제한 영상 검증은 남아 있습니다.

## Android 0.10.0 변경

- 미커밋 상태였던 네이티브 MSE 영상 재생 연결을 완료했습니다. 플레이어 초기화 전 로드 요청이 무시되는 문제와 기본 오디오 전용 설정을 수정했습니다.
- YMusic 4.0.27 공식 APK를 해시 검증하고 ARM64·x86_64 FFmpeg/MSE 라이브러리를 추출합니다. 서브모듈 포인터는 유지합니다.
- `./scripts/check-android.ps1`: 포맷, 정적 분석, 위젯 테스트 18개, 배포 서명 및 `0.10.0+21` APK 검사 통과.
- Android 15 x86_64 에뮬레이터에서 덮어쓰기 설치, 실제 검색 결과 선택, 영상 프레임과 48kHz 오디오 출력, 일시정지·재개, PiP 닫기 후 출력 중단을 확인했습니다.
- 에뮬레이터 360×840, 840×360, 710×840, 840×710 크기에서 영상 비율과 화면 전환을 확인했습니다. 전환 중 오디오 세션 121이 유지됐습니다. 실제 회전 센서·접기 동작과 Fold8·ARM64 실기기는 미검증입니다.
- 내부 데이터 형식 변경은 없습니다. 다음 시작점은 실기기 검증과 엔진 OTA 갱신·복구 확인입니다. [릴리스 노트](releases/0.10.0.md)

## Android 0.9.2 수정

- 홈 피드, 검색과 추천 영상 카드의 풀블리드 썸네일에 `12dp` 라운드 코너(`BorderRadius.circular(12)`)를 적용했다.
- `./scripts/check-android.ps1`에서 포맷, 정적 분석, Flutter 테스트 18개(라운드 코너 반경 검증 포함)와 서명된 Release APK `0.9.2+20`을 확인했다.
- Android 15 에뮬레이터(`emulator-5554`)에 Release APK를 설치하고 실제 검색 화면에서 풀블리드 썸네일의 12dp 라운드 코너를 확인했다. Fold8 실기기 확인은 남아 있다.

## 0.9.1 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.9.1)를 게시했다. 태그의 커밋은 `f72dc7e`이다. [릴리스 노트](releases/0.9.1.md)
- `Replica-0.9.1-release.apk`(24.7MB)와 `Replica-0.9.1-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256은 `50c60cccf13a6e8759e43bf4c4264bbc405f468842405c7829faf798fe7bfbaf`로 일치했다.
- Android 15 에뮬레이터(`emulator-5554`)의 `0.9.1+19`에서 설정 → **업데이트 확인**으로 `현재 최신 버전(v0.9.1)을 사용 중입니다.` 표시를 확인했다.
- 이전 버전에서의 인앱 업데이트 다운로드·취소·설치 흐름, 로그인 계정의 홈 피드, Fold8 실기기 확인은 남아 있다.

## Android 0.9.1 수정

- 홈 피드, 검색과 추천 영상 카드의 썸네일이 좌우 여백 없이 꽉 채워지도록 개편했다.
- `ReplicaBackend`가 영상 피드와 추천 영상에 `channel_url`과 캐시된 `channel_avatar`를 내려주고, UI가 채널 프로필 이미지를 원형으로 표시한다.
- 영상 카드 하단 정보의 구분자를 가운뎃점에서 공백으로 바꾸고, 조회수를 `▷90만` 형식의 삼각형 기호로 표시한다.
- 하단 탭 독에서 **홈** 탭을 **보관함** 왼쪽(`홈` · `보관함` · `검색`)으로 옮겼다.
- `./scripts/check-android.ps1`에서 포맷, 정적 분석, Flutter 테스트 18개와 서명된 Release APK `0.9.1+19`를 확인했다.
- Android 15 에뮬레이터(`emulator-5554`)에서 Release APK를 설치하고 실제 검색 결과의 풀블리드 썸네일, 채널 프로필 이미지, `▷조회수`와 공백 구분자, 하단 탭 순서를 확인했다. 로그인 계정의 홈 피드와 Fold8 실기기 확인은 남아 있다.

## 0.9.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.9.0)를 게시했다. 태그의 커밋은 `8e97ab3`이다. [릴리스 노트](releases/0.9.0.md)
- `Replica-0.9.0-release.apk`(24.7MB)와 `Replica-0.9.0-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256은 `0ff7572849f5f3696c7f2704055cc2b4fd5177ba1dbe4c17744fa243f964b6f9`로 일치했다.
- Android 15 에뮬레이터(`emulator-5554`)에 Release APK `0.9.0+18`을 설치하고 설정의 **업데이트 확인**에서 `현재 최신 버전(v0.9.0)을 사용 중입니다.` 표시를 확인했다.
- 이전 버전에서의 인앱 업데이트 다운로드·취소·설치 흐름, 로그인 계정의 홈 피드, Fold8 실기기 확인은 남아 있다.

## Android 0.9.0 변경

- 홈과 검색에 원본 비율을 유지하는 16:9 영상 카드를 적용했다. 재생시간, 채널, 조회수와 게시 경과 시간을 표시한다. 조회수는 `1023`, `1만`, `1.2만` 형식이다. 게시 경과 시간은 한 단위로 표시한다. 홈과 검색의 하단에서는 YMusic의 다음 페이지를 불러온다.
- 선택된 탭을 다시 누르면 첫 화면으로 돌아간다. 첫 화면에서는 세로 스크롤을 맨 위로 올린다. 이미 맨 위라면 동작하지 않는다.
- 영상에서 기본 재생 컨트롤을 숨기고 탭으로 중앙 재생·일시정지와 우하단 전체화면 버튼을 표시한다. 영상에서 아래로 밀면 PiP로 전환한다. PiP에는 좌상단 재생·일시정지와 우상단 닫기 버튼이 있다. 음악 독은 작은 크기에서도 기존 앨범 표지와 버튼 여백을 사용한다. 두 독의 자리 교대에는 280ms 슬라이드 전환을 사용한다.
- `./scripts/check-android.ps1`에서 포맷, 정적 분석, Flutter 테스트 18개와 서명된 Release APK `0.9.0+18`을 확인했다. 홈·검색 다음 페이지, 탭 재선택, 영상 화면의 재사용, 교대 애니메이션과 음악 독의 크기·간격을 테스트했다.
- Android 15 에뮬레이터에서 0.8.1 위에 설치했다. 실제 검색 카드, 조회수와 경과 시간, 검색 탭 재선택, 영상의 재생·일시정지와 전체화면 복귀를 확인했다. 아래로 밀어 PiP로 전환하고 PiP 버튼과 좌우 이동을 확인했다. 로그인 없이 홈을 열면 YouTube의 시청 안내가 표시됐다. 로그인 계정의 홈 피드와 Fold8 실기기 확인이 남았다.

## Android 0.8.1 수정

- Android 시작 화면에 Replica 포인트 색상 `#FF0035`를 적용했다.
- `./scripts/check-android.ps1`에서 정적 분석과 위젯 테스트 16개가 통과했다. 서명된 Release APK `0.8.1+17`을 Android 15 에뮬레이터의 0.8.0 위에 설치했다. 라이트와 다크 모드에서 시작 화면의 빨간 배경과 중앙 아이콘을 확인했다.

## 0.8.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.8.0)를 게시했다. 태그의 커밋은 `2da453b`이다.
- `Replica-0.8.0-release.apk`와 `.sha256`을 첨부했다. 게시 후 내려받은 APK의 SHA-256은 `9315af7fca428669101f1488c66dddf5453add93b639cc6aef2b104e17ca1aef`와 일치했다.
- Android 15 에뮬레이터에서 0.6.1의 새 버전 안내를 취소해 기존 앱이 유지되는 것을 확인했다. 다시 업데이트를 선택해 GitHub의 APK를 다운로드하고 `0.8.0+16`을 설치했다. 새 앱 설정에 최신 버전 안내가 표시됐다.

## Android 0.8.0 변경

- 음악 재생창과 영상 재생창을 별도로 유지한다. 영상의 앱 내 PiP와 큰 창은 같은 Android 영상 플레이어를 공유한다. 음악 독과 PiP를 함께 표시할 때는 좌우에 나누고 안쪽으로 스와이프하면 교대한다. 아래로 밀면 음악 독 또는 영상 PiP를 닫는다. 분할 화면에서는 최근 재생한 미디어를 큰 창에 두고 탐색 쪽의 독 또는 PiP로 교대한다.
- YMusicV4의 영상 상세, 채널 헤더, 구독, 평점, 댓글, 추천 영상 API를 연결했다. 공유는 Android 공유 창을 사용한다. 태그는 설명에 포함된 해시태그를 표시한다. 별도 태그 목록과 게시일의 상대 시간 변환은 이번 버전의 범위에서 제외했다. [릴리스 노트](releases/0.8.0.md)
- `./scripts/check-android.ps1`로 포맷, 정적 분석, 위젯 테스트 16개, 서명된 Release APK `0.8.0+16`을 확인했다. 위젯 테스트에서 영상 표면 유지, 양방향 독 교대, 작은 음악 독의 버튼 우선순위, 음악 기록 유지, 구독·평점 요청을 확인했다.
- Android 15 에뮬레이터(`webtube_test`)에서 Release APK를 0.7.0 위에 설치했다. 실제 공개 영상을 재생하고 채널 핸들, 통계, 댓글과 추천 영상을 확인했다. 커버 세로에서 PiP와 음악 독을 양방향으로 교대했다. 내부 가로에서 두 큰 창을 교대하는 동안 같은 영상 오디오 출력이 유지됐다. PiP를 아래로 밀자 영상 출력이 중단됐다. 음악 독을 위로 밀어 음악 재생창을 열고, 독을 아래로 닫은 뒤에도 같은 음악 오디오 출력이 유지됐다.
- Fold8 실기기와 로그인한 실제 계정의 구독·평점 확인이 남았다.

## Android 0.7.0 변경

- 설정, 보관함, 검색을 독립된 탭으로 유지한다. 탭은 눌렀을 때 즉시 전환한다. 고급 설정, 재생목록 더보기와 상세 화면은 현재 탭에 쌓이고 오른쪽에서 들어온다. 분할 화면에서는 탭 독의 좌우 스와이프로 음악 재생창과 탭 위치를 교대한다. 검색 영상은 별도 영상 재생창에서 연다.
- 보관함의 음악 재생목록에 **기록**, **저장된 곡**, 사용자 재생목록을 이 순서로 표시한다. 음악 기록은 곡 수 제한 없이 이 기기에 메타데이터를 저장한다. 업데이트 시 이 기기에 캐시한 현재 기기 기록, 이전 공용 기록 또는 동기화 대기곡을 로컬 기록으로 이전한다. 이전에 만든 원격 목록은 YouTube에서 확인할 수 있다. [릴리스 노트](releases/0.7.0.md)
- 다이얼로그의 기본 최소 높이는 180 dp, 최대 높이는 520 dp, 좌우 패딩은 18 dp다. 내용이 길면 스크롤한다. **설정 → 고급**에서 이 수치를 바꾼다. 폴더블에서는 분할 화면 가운데 여백도 조정한다. 저장 용량은 한 줄에서 입력하며 0은 제한 없음이다.
- `./scripts/check-android.ps1`로 포맷, 정적 분석, 위젯 테스트 16개, 서명된 Release APK `0.7.0+15`를 확인했다. `./gradlew.bat :replica-backend:test`에서 테스트 2개가 통과했다. `dist/Replica-0.7.0-release.apk`의 SHA-256은 `302e1d3225dbf09756863031dfba77ae5d4c46c8b197b8f6c3356a97bfc010cd`이다.
- Android 15 에뮬레이터(`webtube_test`)에서 0.6.1 위에 Release APK를 설치했다. 비행기 모드에서 기존 기록, 저장된 음원의 48 kHz 출력, 일시정지 후 출력 중단, 앱 재실행 후 기록 유지를 확인했다. 커버·내부 크기의 세로·가로 전환에서 오디오 세션이 유지됐다. 내부 가로에서 탭 독 스와이프로 위치를 바꿨다. 탭 복귀 시 상세 유지, 저장 용량 0, 다이얼로그 최대 높이 입력을 확인했다.
- 검색 결과를 눌러 독립된 영상 재생창을 열었다. 창을 닫은 뒤 검색 결과에 복귀했고 로컬 음악 기록의 곡 수가 유지됐다.
- Fold8 실기기에서 접기·펼치기 전후 재생 위치 유지와 가운데 여백 옵션의 표시를 확인하는 작업이 남았다. 위젯 테스트에서 네 가지 화면 크기와 가운데 여백 조정, 100곡을 넘는 기록의 이전을 확인했다.

## 0.6.1 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.6.1)를 게시했다. 태그의 커밋은 `7bdc3de`이다.
- `Replica-0.6.1-release.apk`와 `.sha256`을 첨부했다. 게시 후 내려받은 APK의 SHA-256은 `b19419c983746855edf195dbc2e058d3f7f2bb945ca5caafbb52c4bd4e1b1adb`와 일치했다.
- Android 15 에뮬레이터에서 0.6.0의 새 버전 안내와 **나중에** 선택 후 기존 버전 유지를 확인했다. 다시 업데이트를 선택해 `0.6.1+14`를 설치했다. 설정 화면에서 최신 버전 표시를 확인했다.

## Android 0.6.1 수정

- 더보기, 상세, 설정과 Android 창은 오른쪽에서 들어오고 뒤로 가면 오른쪽으로 나간다. 전체화면 음악 재생창은 아래에서 올라오고 닫을 때 아래로 내려간다.
- 순서 편집 독은 기본 탭 독과 같은 원형 버튼과 캡슐을 사용한다. 왼쪽에 전체 선택을 두고 캡슐의 같은 너비 두 칸에 추가와 삭제를 표시한다.
- `./scripts/check-android.ps1`로 Dart 포맷, 정적 분석, 위젯 테스트 16개, 서명된 Release APK `0.6.1+14`를 확인했다. 위젯 테스트에서 화면 전환 방향, 편집 독 크기, 선택 해제 후 버튼 비활성화를 확인했다.
- Android 15 에뮬레이터(`webtube_test`)에서 로그인 창의 전환 방향과 편집 독의 배치를 확인했다. 곡 순서를 변경하고 확정한 뒤 상세 화면에 반영된 것을 확인했다. Fold8 실기기 확인은 남아 있다.

## 0.6.0 배포 결과

- [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.6.0)를 게시했다. 태그의 커밋은 `459b288`이다.
- `Replica-0.6.0-release.apk`와 해당 `.sha256`을 첨부했다. 게시 후 내려받은 APK의 SHA-256은 `c80359b1b8e718dc275dd3f314bf842e38ae6604745d91b6863acc3ecdc5f956`과 일치했다.
- Android 15 에뮬레이터에서 설정의 업데이트 확인으로 0.5.2의 새 버전 안내와 **나중에** 선택 후 기존 버전 유지를 확인했다. 첫 설치 시도에서는 이전 앱이 임시 캐시에 저장해 APK 경로 검증에 실패했다. 이전 앱을 다시 실행해 앱 내 업데이트를 완료했다. 새 앱에 `0.6.0+13`이 설치됐고 설정에 최신 버전으로 표시됐다.
- 에뮬레이터의 내부 가로 크기에서 본문 스와이프로 재생창을 오른쪽으로 옮기고, 탭 독 스와이프로 재생창 위치를 유지하면서 검색 탭으로 이동했다.

## Android 0.6.0 변경

- 검색 결과의 재생을 YouTube 영상 스트리밍에 연결했다. 영상 아래에 제목, 채널명과 재생 화면의 동작을 표시한다. 검색 영상은 음악을 다운로드하거나 음악 기록에 추가하지 않는다.
- 보관함에 음악 기록과 음악 재생목록을 가로 카드로 표시한다. 이름 옆의 세로 점 버튼으로 항목 메뉴를 열고, **더보기**로 제목 중심의 세로 목록을 연다. 전체 목록과 상세 화면에 왼쪽에서 들어오는 화면 전환을 적용했다.
- 분할 화면 본문에서 좌우 위치를 교체한다. 단일·분할 화면 모두 하단 탭 독에서 탭을 전환한다.
- 음악 기록 동기화에서 곡을 옮길 때 바로 앞에 배치할 곡의 항목 ID를 전달하고 원격 반영을 재확인한다. 동기화 실패 문구의 한국어를 복구했다.
- `./scripts/check-android.ps1`로 Dart 포맷, 정적 분석, 위젯 테스트 16개, Release APK 서명과 버전 `0.6.0+13`을 확인했다. Android Gradle의 `:replica-backend:test`에서 재생목록 규칙 테스트 2개가 통과했다.
- Android 15 에뮬레이터(`webtube_test`)에서 0.5.2 위에 덮어 설치했다. Release APK에서 음악 재생목록의 더보기와 상세 화면 복귀, 검색 영상의 화면과 48kHz 오디오 출력을 확인했다. 영상 화면을 닫은 뒤 오디오가 중단되고 검색 결과가 다시 표시됐다. 저장된 곡은 0곡이었다. Fold8 실기기와 실제 YouTube 계정에서 원격 음악 기록 동기화 검증이 남아 있다.

## Android 0.5.4 수정

- 분할 화면에서 저장된 위치가 없으면 재생창을 왼쪽에 표시한다. 좌우 전환 제스처와 위치 저장을 지원한다.
- `./scripts/check-android.ps1`로 Dart 포맷, 정적 분석, 위젯 테스트 15개를 확인했다. `dist/Replica-0.5.4-release.apk`의 배포 서명, 패키지 ID, 버전 `0.5.4+12`, SHA-256을 검증했다.
- Android 15 에뮬레이터(`webtube_test`)에서 Release APK를 실행했다. 내부 가로 크기에서 왼쪽 기본 배치, 양쪽 제스처로 위치 전환, 앱을 다시 열었을 때 오른쪽 선택 복원, 세로에서 가로로 돌아왔을 때 왼쪽 배치 복원을 확인했다. 커버 세로·가로 크기에서는 보관함이 화면 전체 너비를 사용하는 것을 확인했다.
- Fold8 실기기에서 커버·내부 화면의 회전과 접기·펼치기 전후 배치 및 재생 상태 확인이 남아 있다.

## Android 0.5.3 수정

- 곡 선택 모드의 **전체 선택** 버튼을 상단에서 하단 독 좌측(기존 설정 버튼 자리)으로 옮기고 같은 크기(62×62 원형)로 맞췄다.
- 전체 선택 원형 버튼의 아이콘 아래에 `전체` 문구를 표시한다.
- `./scripts/check-android.ps1` 통과. Dart 포맷, 정적 분석, 위젯 테스트 15개(하단 좌측 62×62 원형 전체 선택 버튼과 `전체` 문구·상태 전환 확인 포함), Release APK(24.5MB) 서명 및 버전 `0.5.3+11`을 확인했다.
- Fold8 실기기와 에뮬레이터 화면 확인은 미검증이다. GitHub Release 게시 전 상태이며 `dist/Replica-0.5.3-release.apk`에 빌드 산출물을 생성했다.

## 0.5.2 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.5.2)를 게시했다. 태그 커밋은 `e34b2d5`이다.
- `Replica-0.5.2-release.apk`(24.5MB)와 `Replica-0.5.2-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256이 `e91c6f79af73097a2f3d6db14c21497b063f1a3553166846e7d7851064b2e8ca`로 일치했다.

## Android 0.5.2 수정

- 곡 선택 모드 상단 좌측의 **전체 선택** 버튼을 우측 확정 버튼과 같은 42×42 원형 버튼(`_DockCircleButton`)으로 변경했다.
- 선택 모드 하단 독의 **삭제** 버튼 옆에 **재생목록에 추가** 버튼을 추가했다. 선택한 여러 곡을 한 번에 기존 재생목록이나 새 재생목록에 추가하고 원격 동기화를 수행한다.
- `./scripts/check-android.ps1` 통과. 정적 분석, 위젯 테스트 15개(원형 전체 선택 버튼 크기·상태 전환 및 재생목록에 추가 버튼 확인 포함), Release APK(24.5MB) 서명 및 버전 `0.5.2+10`을 확인했다.

## 0.5.1 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.5.1)를 게시했다. 태그 커밋은 `196a888`이다.
- `Replica-0.5.1-release.apk`(24.5MB)와 `Replica-0.5.1-release.apk.sha256`을 첨부했다. 게시 전후 내려받은 APK의 SHA-256이 `64ee7109f5097f2923885a98db09ad3071c85e8c256a9b09ad911d5643a44402`로 일치했다.

## Android 0.5.1 수정

- `ymusic-io/ffmpeg-build`(`n9.1-dev-18-g90cca8111b`)의 사전 빌드 Android `libffmpeg.so`(arm64-v8a·x86_64)를 체크섬 검증 후 스테이징하도록 `scripts/check-android.ps1`을 보완했다. `ReplicaBackend`가 `vendor/YMusicV4`의 `Ffmpeg.toOpus` / `Ffmpeg.toM4a`를 호출해 Opus 선택 시 `.opus`(Ogg Opus), M4A 선택 시 커버 아트·메타데이터 포함 `.m4a`로 저장한다.
- 화면 상단의 뒤로 버튼을 제거했다. Android 뒤로 가기로 화면과 곡 선택을 닫는다. 곡을 길게 누르면 해당 곡을 선택한다. 기존 뒤로 버튼 위치의 원형 버튼은 모든 곡이 선택됐을 때 체크를 표시한다.
- 더보기의 편집은 상세 화면 위에 재생목록 설정 다이얼로그를 연다. 이름과 자동 다운로드를 저장한다. 저장된 곡과 재생 기록은 시스템 목록이므로 이름을 고정한다.
- 자동 다운로드는 안 함, Wi-Fi에서만, 항상 중 목록별로 설정한다. 기존 0.5.0에서 켠 목록은 항상으로 읽는다. 안 함이 기본이다. Wi-Fi 모드는 개별 다운로드 시작 전에 활성 연결을 확인한다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 15개, Release APK(24.5MB) 서명과 버전 0.5.1+9를 확인했다. 위젯 테스트에서 다이얼로그 저장·취소, 이름 변경, Wi-Fi 유무와 새 곡 다운로드를 검증했다.
- Android 에뮬레이터(`webtube_test`)에서 0.5.1 Release APK 설치 후 `10 Second Piano Piece 1.opus` 변환 다운로드(8초)와 자동 재생(`USAGE_MEDIA` / `CONTENT_TYPE_MUSIC`, `state:started`, 48kHz)을 확인했다. 다이얼로그의 세 옵션, 길게 누른 곡 선택, 전체 선택, 가로 회전 후 선택 유지도 확인했다. Fold8 실기기와 실제 YouTube 자동 다운로드는 미검증이다.

## Android 0.5.0 수정

- 편집 중에도 재생목록 상세 화면의 커버, 제목, 곡 목록을 유지한다. 각 행의 왼쪽에서 곡을 선택하고 일반 재생목록의 오른쪽 손잡이로 순서를 바꾼다. 하단 독은 슬라이드 전환한다.
- 일반 YouTube 재생목록의 편집 화면에 동기화 시 자동 다운로드 체크박스를 표시한다. 기본값은 꺼짐이다. 확정한 목록별 설정은 기기에 보관하고, 동기화 후 누락된 파일만 요청한다. 기존 설정 파일은 자동으로 꺼짐으로 해석한다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 15개, Release APK 서명과 버전 0.5.0+8을 확인했다. 위젯 테스트에서 기본값, 편집 취소, 확정, 새로고침 뒤 새 곡만 다운로드를 검증했다.
- Android 에뮬레이터에서 0.4.3 위에 설치했다. 저장된 곡 편집의 제목과 독을 확인했다. 세로에서 전체 선택 후 가로로 회전해 선택 유지도 확인했다. Fold8 실기기와 실제 YouTube 자동 다운로드는 미검증이다.

## 0.4.3 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.4.3)를 게시했다. 태그 커밋은 cac1138이다.
- Replica-0.4.3-release.apk와 체크섬을 첨부했다. 게시 전후 내려받은 APK의 SHA-256이 48eee754eb9b913b3b2da8b21223fa3a6f795a6102c7c6548269b13b2c052b82 로 일치했다.

## Android 0.4.3 수정

- 현재 오디오를 먼저 정지한다. 저장된 곡은 바로 준비하고, 미저장 곡은 다운로드 완료 응답으로 받은 파일 경로를 재생기에 전달한다.
- Android Media3 폴백과 Flutter가 중복 요청하던 오디오 포커스를 Flutter에서 관리한다. Android 브리지는 준비가 완료될 때 파일 로드 응답을 보낸다.
- 재생목록과 저장된 곡 편집에서 원형 선택 표시와 전체 선택·삭제 독을 사용한다. 상단 체크로 변경을 저장한다. 일반 재생목록은 드래그로 순서를 변경한다. 동기화 성공·대기 알림을 제거했다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 14개, Release APK 서명과 버전 0.4.3+7을 확인했다.
- Android 에뮬레이터 Release APK에서 0.4.2 위 설치, 저장곡 첫 탭의 48kHz 오디오 출력, 곡 전환, 일시정지, 확정 뒤 선택 파일 삭제를 확인했다.
- 다음 확인은 실제 YouTube 미저장 곡 재생과 Fold8 커버·내부의 세로·가로 전환이다.

## 0.4.2 배포 결과

- [GitHub 최신 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.4.2) 게시 확인. 태그 커밋은 64474d8이다.
- Replica-0.4.2-release.apk와 Replica-0.4.2-release.apk.sha256을 첨부했다. 게시 전후 내려받은 APK의 SHA-256은 f77bd65f1d0c639f3d53fee7d077189610e23c26e3f4447321f3c1a0772817fa 로 일치했다.

## Android 0.4.2 수정

- YMusic의 yplrm1 토큰에서 곡 항목 ID를 추출하도록 수정했다. 곡 이동과 앞 곡 지정에 같은 규칙을 사용한다.
- 목록 생성·조회·이름 변경의 Android 응답과 요청을 Flutter 규격에 맞췄다. 기기별 목록이 없고 History.rm이 있으면 하나를 History.기기이름.rm으로 변경한다. 기존 중복 목록은 보존한다. 새 목록은 첫 곡 기록 전에 ID를 저장한다.
- 최근 재생한 곡을 원격 기록 목록 맨 앞으로 이동하고 최대 100곡을 유지한다.
- ./scripts/check-android.ps1 통과. 정적 분석, 위젯 테스트 14개, 서명된 Release APK 0.4.2+6 검증 완료. 기존 History 이름 변경 후 세 번의 재생 요청이 같은 ID를 쓰는지 검사했다. Gradle :replica-backend:test에서 엔진 토큰 회귀 테스트 통과.
- Android 에뮬레이터에서 0.4.1 위에 0.4.2 설치 및 실행을 확인했다. 다음 확인은 실제 YouTube 계정에서 목록 순서를 바꾸고 다른 클라이언트에서 다시 읽는 것과 Fold8 실기기 확인이다.

## 0.4.1 배포 결과

- 최신 [GitHub Release](https://github.com/tyt0815/Replica/releases/tag/v0.4.1) 게시 완료. 태그 커밋은 79bce59다.
- Replica-0.4.1-release.apk와 해당 .sha256 파일을 게시했다. 게시 전후 내려받은 APK의 SHA-256은 8d67290b7e594261617dd39b65adea78e32977e2302eea7b8be883a82852504a로 일치했다.
- 읽기 전용 Android 에뮬레이터에서 배포 APK 0.4.0 설치 후 0.4.1 덮어쓰기에 성공했다. 패키지 버전과 업데이트 후 앱 시작을 확인했다. Fold8 실기기와 실제 계정의 재생목록 동기화는 미검증이다.

## Android 0.4.1 수정

- 재생목록 편집 시 YouTube 항목 ID로 곡을 이동한다. 원격 순서를 확인한 뒤 버전이 포함된 목록 이름을 반영한다.
- Android 기본·원형 런처 아이콘 XML 네 개를 ReplicaTube 원본과 해시로 대조했다. 배경은 #FF0035다.
- ./scripts/check-android.ps1 통과. 정적 분석과 위젯 테스트 14개, Release APK 서명 및 버전 0.4.1+5를 확인했다.
- 연결된 Android 기기가 없어 실제 계정의 재생목록 순서와 Fold8 런처 표시는 미검증이다. 다음 확인은 곡 이동 후 다른 기기에서 같은 목록을 다시 여는 것이다.

## Android 시험판 0.4.0

`crates/replica-music-core` Rust 코드와 Flutter 내부 네트워크·재생 코드(`HttpClient`, `just_audio`, `ffi`)를 모두 제거했다. Flutter(`apps/replica/lib`)는 UI와 `MethodChannel` 브리지만 담당한다.

- **공통 Kotlin 백엔드 (`apps/replica/android/replica-backend`)**: `vendor/YMusicV4`를 수정 없이 Gradle `includeBuild`로 연결했다.
  - 검색(`yt/search`), 계정 정보(`yt/account`), 보관함·재생목록 조회(`yt/library`, `yt/playlist`), 곡 추가·제거(`yt/playlist/add`, `yt/playlist/remove`), SABR 오디오 다운로드(`DynamicEnginePlayer` + `SabrSpecBuilder` + `SabrSession`), 썸네일 로딩(`KmpHttpClient`)은 모두 `vendor/YMusicV4` 모듈을 사용한다.
  - `vendor/YMusicV4`에 없는 빈 `.rm` 목록 생성, 목록 이름 변경·삭제, 곡 순서 동기화, 기기별 재생 기록, GitHub Releases 앱 업데이트(`tyt0815/Replica`), 오류 로그 저장은 상위 저장소의 순수 Kotlin 백엔드에서 YMusic의 `:kmpHttp:core`와 공유 쿠키를 재사용해 보완했다.
- **Android 어댑터 (`apps/replica/android/app`)**: `WebViewCookieJar`, `YMusicPlayerBridge`(`LocalPlayer` 우선, `ffmpeg-build` 부재 시 Media3 `ExoPlayer` 폴백), `AppUpdatePlugin`, `WebLoginActivity`, `proguard-rules.pro`(QuickJS/MSE JNI keep)를 연결했다.

## 확인한 동작

- `0.4.0` 커밋 `6078b51`에 태그 `v0.4.0`을 붙여 [v0.4.0 릴리스](https://github.com/tyt0815/Replica/releases/tag/v0.4.0)를 게시했다.
- 첨부 파일은 `Replica-0.4.0-release.apk`(19.9MB)와 `Replica-0.4.0-release.apk.sha256`이다. `./scripts/release-android.ps1`로 게시 전후 내려받은 APK의 SHA-256(`fadf9064e994f299173655bd81f928094f7ca989b5dbe4e45094ea13f3eead10`) 일치를 확인했다.
- `git submodule status --recursive`: `vendor/YMusicV4` 변경 없음 확인.
- `./scripts/check-android.ps1`: `flutter pub get`, `dart format`(0 changed), `flutter analyze`(이슈 없음), 위젯 테스트 14개 통과, Release APK(`dist/Replica-0.4.0-release.apk`, 19.9MB) 빌드 및 배포 인증서 지문(`4b61423c...`)·패키지 ID(`io.replicamedia.replica`)·버전(`0.4.0+4`) 검증 완료.
- Android 15 x86_64 에뮬레이터(`emulator-5580`) 검증:
  - 기존 `0.3.0`(`versionCode=3`) 위에 `0.4.0`(`versionCode=4`) Release APK 덮어쓰기 설치 성공.
  - `vendor/YMusicV4` QuickJS `DynamicEngineManager`를 통한 `10 second piano` 검색 결과 정상 표시.
  - `vendor/YMusicV4` `DynamicEnginePlayer` + `SabrSession`을 통한 `10 Second Piano Piece 1.webm` 다운로드(8초) 완료.
  - 미니 플레이어 재생 시 `USAGE_MEDIA` / `CONTENT_TYPE_MUSIC` 오디오 출력(`state:started`, 48kHz)과 일시정지 시 출력 중단 확인.

## 미해결 항목

- ARM64 실기기 검증은 남아 있다.
- Fold8 커버·내부 화면의 세로·가로 회전과 접기·펼치기 실기기 검증은 남아 있다(위젯 테스트로 4가지 화면 상태 레이아웃은 검증됨).
- `ffmpeg-build`가 로컬에 없어 MSE 스트리밍 플레이어와 `AudioFxNative`는 비활성 상태이며, 로컬 재생은 Media3 `ExoPlayer` 폴백으로 동작한다.

## 다음 시작점

영상 재생 화면과 FFmpeg/MSE 스트리밍 연결, 엔진 JS OTA 수신·복구 검증, Windows 데스크톱 사이드카/JNI 연결을 진행한다.

## 배포 인계

Replica Music의 작업 지침, README, 환경·검증·빌드 스크립트와 게시된 v0.16.1을 대조했다. Replica는 기존 빌드 스크립트의 APK별 `.sha256` 이름을 사용한다. [참고 릴리스](https://github.com/tyt0815/ReplicaMusic/releases/tag/v0.16.1)

Replica 0.1.0은 디버그 키로 서명한 로컬 시험판이다. 0.2.0부터 전용 배포 인증서를 사용한다. 공개 저장소의 최신 릴리스를 설정 화면에서 확인한다. APK 크기와 GitHub가 제공한 SHA-256을 대조한 뒤 시스템 설치 화면을 연다. 배포 시 [릴리스 작업](../AGENTS.md#릴리스-작업)을 따른다.
