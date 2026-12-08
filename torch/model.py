import torch
import torch.nn as nn

class SpatialAttention1D(nn.Module):
    """
    1D Spatial Attention Module
    """
    def __init__(self, in_channels):
        super().__init__()
        self.conv = nn.Sequential(
            nn.Conv1d(in_channels, in_channels // 2, kernel_size=1),
            nn.ReLU(inplace=True),
            nn.Conv1d(in_channels // 2, 1, kernel_size=1),
            nn.Sigmoid()
        )

    def forward(self, x):
        attn_weights = self.conv(x)
        return x * attn_weights


class CNNAttentionModel(nn.Module):
    """
    개선된 1D CNN + Attention 모델 (Pooling 완전 제거 버전)
    - MaxPool1d 제거
    - Stride Conv로 점진적 downsampling
    - Multi-scale feature 추출
    - Regressor 강화
    """
    def __init__(self):
        super().__init__()
        
        self.feature_extractor = nn.Sequential(
            # Layer 1: Sharp Peak & Spike Capture (고주파 특징)
            nn.Conv1d(1, 32, kernel_size=9, padding=4, stride=2),
            nn.BatchNorm1d(32),
            nn.ReLU(inplace=True),
            
            # Layer 2: Decay Pattern & 중간 스케일
            nn.Conv1d(32, 64, kernel_size=15, padding=7, stride=2),
            nn.BatchNorm1d(64),
            nn.ReLU(inplace=True),
            
            # Layer 3: Global Shape & Baseline Drift
            nn.Conv1d(64, 128, kernel_size=21, padding=10, stride=2),
            nn.BatchNorm1d(128),
            nn.ReLU(inplace=True),
            
            # Layer 4: Wider receptive field (pooling 없이)
            nn.Conv1d(128, 256, kernel_size=31, padding=15, stride=1),
            nn.BatchNorm1d(256),
            nn.ReLU(inplace=True),
        )
        
        self.attention = SpatialAttention1D(256)
        self.global_pool = nn.AdaptiveAvgPool1d(1)
        
        # 강화된 Regressor
        self.regressor = nn.Sequential(
            nn.Linear(256, 512),
            nn.ReLU(inplace=True),
            nn.Dropout(0.35),
            
            nn.Linear(512, 256),
            nn.ReLU(inplace=True),
            nn.Dropout(0.3),
            
            nn.Linear(256, 128),
            nn.ReLU(inplace=True),
            nn.Dropout(0.25),
            
            nn.Linear(128, 1)
        )

    def forward(self, x):
        # x shape: (batch, 1, seq_length)
        x = self.feature_extractor(x)
        x = self.attention(x)
        x = self.global_pool(x).squeeze(-1)   # (batch, 256)
        x = self.regressor(x)                 # (batch, 1)
        return x


# ==================== 모델 정보 확인용 ====================
if __name__ == "__main__":
    model = CNNAttentionModel()
    print(model)
    
    # 파라미터 수 확인
    total_params = sum(p.numel() for p in model.parameters() if p.requires_grad)
    print(f"\n총 학습 가능한 파라미터 수: {total_params:,} 개")
    
    # 더미 입력 테스트
    dummy_input = torch.randn(16, 1, 10000)   # batch=16, channel=1, length=10000
    output = model(dummy_input)
    print(f"Input shape : {dummy_input.shape}")
    print(f"Output shape: {output.shape}")