# 작은 창의 글자가 우글거리는 이유와 v1.2.4 의 처방

미러링 창을 작게 줄여 쓸 때 한글 테두리가 자글자글해지는 원인은 두 가지이며, v1.2.4 는 두 축을
모두 손봤습니다. 아래 근거는 앱에 넣은 **scrcpy 5.0.1** 의 실제 소스·바이너리에서 확인한 것입니다.

## 1. 압축 노이즈 (H.264 4:2:0 · 16Mbps)

- 흰 글자와 어두운 배경이 만나는 경계에서 DCT 링잉과 모스키토 노이즈가 생깁니다.
- v1.2.3 은 H.264(기본값) 16Mbps 로 받았습니다. 1220×2712 화면에서는 정지 글자에도 노이즈가 남습니다.
- **v1.2.4**: `--video-codec=h265` + `--video-bit-rate=24M`.
  HEVC 는 같은 화질에서 H.264 보다 적은 비트를 쓰므로, 같은 비트레이트에서 경계 노이즈가 줄어듭니다.
- 해상도는 줄이지 않습니다. `--max-size` 를 넣으면 2712px 세로 폰의 가로가 576px 로 반 토막 나
  글자가 뭉개집니다(v1.2.2 실기 확인).

## 2. 축소 필터링 (OpenGL 밉맵)

scrcpy 소스 `app/src/texture.c` 는 렌더러 이름이 `opengl` 로 시작할 때만 밉맵을 켭니다.

```c
bool use_opengl = renderer_name && !strncmp(renderer_name, "opengl", 6);
...
if (mipmaps) {
    bool supports_mipmaps =
        sc_opengl_version_at_least(gl, 3, 0, /* OpenGL 3.0+ */
                                       2, 0  /* OpenGL ES 2.0+ */);
    if (supports_mipmaps) {
        LOGI("Trilinear filtering enabled");
        tex->mipmaps = true;
    }
}
...
} else if (mipmaps) {
    LOGD("Trilinear filtering disabled (not an OpenGL renderer)");
}
```

`app/src/opengl.c` 는 밉맵이 켜지면 최소 필터를 `GL_LINEAR_MIPMAP_LINEAR` 로 두고 LOD 바이어스를
`-1.0` 으로 낮춰(조금 더 선명하게) 그립니다.

```c
gl->TexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR);
if (!gl->is_opengles) {
    gl->TexParameterf(GL_TEXTURE_2D, GL_TEXTURE_LOD_BIAS, -1.f);
}
```

따라서:

- `--render-driver=opengl` 을 유지합니다. macOS 기본 metal 렌더러에서는 위 분기로 들어가지 않아
  밉맵·트라이리니어가 꺼집니다.
- `--no-mipmaps` 는 **넣지 않습니다.** 넣으면 밉맵이 꺼져 오히려 축소 품질이 떨어집니다.

## 3. H.265 를 못 쓰는 기기·맥

기기에 HEVC 인코더가 없으면 scrcpy-server 가 다음 줄을 남기고 끝납니다
(`server/.../video/SurfaceEncoder.java`).

```
[server] ERROR: Could not create default video encoder for h265
```

맥에서 HEVC 디코더를 열지 못하면 scrcpy 가 `Decoder 'h265': no decoder for h265` 또는
`could not open codec` 을 남깁니다.

앱은 **이번 실행에서 새로 붙은 로그**만 읽어(이전 실행의 문구와 섞이지 않게) 위 문구가 있으면
같은 설정 그대로 `--video-codec=h264` 로 한 번만 다시 실행합니다. 한 번 실패한 기기는
`hevcUnsupportedSerials` 에 기억해 다음 연결부터는 H.264 로 바로 시작합니다.
정상 실행 로그의 `Using video encoder: '…hevc.encoder'` 같은 줄은 실패로 보지 않습니다.

## 남는 한계

1배율(비-HiDPI) 외장 모니터에서 1220px 폰 화면을 2~3배 줄여 보면 화면의 물리 픽셀 수가 모자랍니다.
압축 노이즈와 축소 필터링을 최적화해도, 같은 창을 레티나(2배율) 화면으로 옮기면 더 또렷합니다.
