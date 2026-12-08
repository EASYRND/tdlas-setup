1. ./setup
2. reboot
3. ./setup_nvme

## TDLAS AI 런타임

`tdlas` 설치 시 CPU용 PyTorch `2.12.1`을 격리된
`/opt/tdlas/ai/.venvs/tdlas-ai` 가상 환경에 설치합니다
(`TDLAS_TORCH_VERSION`으로 버전을 변경할 수 있습니다).
`01-install_packages.sh`는 Python 3, venv, pip를 설치합니다. `07-ai.sh`를 단독으로
실행하는 경우에도 필요한 시스템 패키지의 설치 여부를 확인하고, 누락된 패키지를
설치한 뒤 가상 환경과 PyTorch, NumPy를 구성합니다. CMake는 해당 환경에 포함된
LibTorch를 사용하고, 설치된 실행 파일의 런타임 경로를 LibTorch 라이브러리로
설정합니다. 따라서 root 권한으로 실행되는 `tdlas` 서비스는 `HOME` 환경 변수에
의존하지 않습니다. 별도의 LibTorch 다운로드나 외부 추론 API는 필요하지 않습니다.
DAS/WMS만 설치하는 경우에는 PyTorch를 설치하지 않습니다.
TDLAS 설치 시 `07-ai.sh`는 `torch/export_ai_model.py`와 `torch/model.py`도
`/opt/tdlas/ai`에 설치합니다. 런타임 변환기는 별도의 CNN 저장소 없이 이 파일들을
사용할 수 있습니다.

AI 환경만 별도로 구성하려면 ARM64 장치에서 저장소 루트의 `setup-ai-env.sh`를
실행합니다. 이 스크립트는 필요한 경우 `sudo` 권한으로 다시 실행한 뒤 `TDLAS_TYPE=tdlas`
를 설정하고 `07-ai.sh`를 호출합니다. 따라서 `07-ai.sh`의 PyTorch·NumPy 설치와
변환 스크립트 설치를 그대로 재사용하며, `setup` 전체를 실행할 필요가 없습니다.

TDLAS 릴리스 빌드는 `TDLAS_ENABLE_AI=ON`을 활성화하고 동일한 가상 환경의
LibTorch CMake 패키지를 사용합니다. 따라서 대상 장치에서 ARM64용 PyTorch 휠을
설치할 수 있도록 네트워크에 연결되어 있어야 하며, PyTorch와 종속 패키지를 위한
디스크 공간이 충분해야 합니다.

CNN 학습 환경에서 모델을 빌드한 뒤 TorchScript 모델로 내보내고, 설정된 모델
경로에 복사합니다.

```bash
"/opt/tdlas/ai/.venvs/tdlas-ai/bin/python" tools/export_ai_model.py \
  --source-dir /path/to/cnn/src \
  --checkpoint /path/to/cnn/checkpoints/best_model.pth \
  --output /opt/tdlas/models/cnn_attention.pt
```

설치 과정에서 `/opt/tdlas/models`와 `/etc/opt/tdlas/recipe/ai` 디렉터리를 생성합니다.
학습된 체크포인트는 이 설치 과정에 포함되어 있거나 자동으로 다운로드되지 않습니다.
`MODE=5`를 선택하기 전에 내보낸 `cnn_attention.pt` 파일을 준비해야 합니다.
