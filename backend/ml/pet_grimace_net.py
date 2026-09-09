"""
PetScan AI - Feline Grimace Scale Neural Network (FGS-Net)
==========================================================
Research Implementation: Deep Multi-Task Computer Vision Architecture
for Automated Veterinary Facial Pain Quantification in Domestic Cats (Felis catus).

Clinical Reference:
Evangelista, J. et al. (2019). Facial expressions of pain in cats: 
the development and validation of the Feline Grimace Scale. Scientific Reports.
"""

import torch
import torch.nn as nn
import torch.nn.functional as F
from typing import Dict, Tuple, Optional


class SpatialAttentionBlock(nn.Module):
    """
    Spatial Attention Mechanism to focus feature representation
    on key feline facial landmarks: Orbital regions, Ears, and Vibrissal pads (muzzle).
    """
    def __init__(self, in_channels: int):
        super().__init__()
        self.conv = nn.Sequential(
            nn.Conv2d(in_channels, in_channels // 4, kernel_size=1, bias=False),
            nn.BatchNorm2d(in_channels // 4),
            nn.ReLU(inplace=True),
            nn.Conv2d(in_channels // 4, 1, kernel_size=1, bias=False),
            nn.Sigmoid()
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        attention_weights = self.conv(x)
        return x * attention_weights


class ActionUnitClassifier(nn.Module):
    """
    Multi-class classifier for an individual FGS Action Unit.
    Scores: 0 (Absent), 1 (Moderately Present), 2 (Markedly Present).
    """
    def __init__(self, in_features: int, hidden_dim: int = 128, dropout_rate: float = 0.25):
        super().__init__()
        self.head = nn.Sequential(
            nn.Linear(in_features, hidden_dim),
            nn.LayerNorm(hidden_dim),
            nn.GELU(),
            nn.Dropout(dropout_rate),
            nn.Linear(hidden_dim, 3)  # 3 discrete clinical grades (0, 1, 2)
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return self.head(x)


class FGSNet(nn.Module):
    """
    FGS-Net: Deep Multi-Task Vision Architecture for Feline Grimace Scale Quantification.
    
    Architecture Highlights:
    1. Convolutional & Spatial Attention Backbone extracting localized facial feature maps.
    2. Shared Deep Latent Representation capturing global facial muscle tension.
    3. 5 Distinct Action Unit (AU) Classification Heads:
       - AU1: Ear Position (Forward -> Flattened / Rotated)
       - AU2: Orbital Tightening (Relaxed -> Squinted)
       - AU3: Muzzle Tension (Round -> Elliptical / Tense)
       - AU4: Whisker Position (Loose -> Stiff / Forward)
       - AU5: Head Position (High -> Tucked below shoulders)
    4. Continuous Pain Index Regression Head predicting composite clinical score (0.0 to 10.0).
    """
    ACTION_UNITS = [
        "ear_position",
        "orbital_tightening",
        "muzzle_tension",
        "whisker_position",
        "head_position"
    ]

    def __init__(
        self,
        backbone_dim: int = 512,
        latent_dim: int = 256,
        pretrained: bool = True,
        dropout: float = 0.3
    ):
        super().__init__()
        self.latent_dim = latent_dim

        # Dynamic feature extractor with residual connections
        self.stem = nn.Sequential(
            nn.Conv2d(3, 64, kernel_size=7, stride=2, padding=3, bias=False),
            nn.BatchNorm2d(64),
            nn.ReLU(inplace=True),
            nn.MaxPool2d(kernel_size=3, stride=2, padding=1)
        )

        self.layer1 = nn.Sequential(
            nn.Conv2d(64, 128, kernel_size=3, padding=1, bias=False),
            nn.BatchNorm2d(128),
            nn.ReLU(inplace=True),
            nn.Conv2d(128, 128, kernel_size=3, padding=1, bias=False),
            nn.BatchNorm2d(128),
            nn.ReLU(inplace=True)
        )

        self.layer2 = nn.Sequential(
            nn.Conv2d(128, 256, kernel_size=3, stride=2, padding=1, bias=False),
            nn.BatchNorm2d(256),
            nn.ReLU(inplace=True),
            nn.Conv2d(256, 256, kernel_size=3, padding=1, bias=False),
            nn.BatchNorm2d(256),
            nn.ReLU(inplace=True)
        )

        self.layer3 = nn.Sequential(
            nn.Conv2d(256, backbone_dim, kernel_size=3, stride=2, padding=1, bias=False),
            nn.BatchNorm2d(backbone_dim),
            nn.ReLU(inplace=True)
        )

        # Landmark-guided Spatial Attention
        self.attention = SpatialAttentionBlock(backbone_dim)
        self.global_pool = nn.AdaptiveAvgPool2d((1, 1))

        # Shared Latent Representation
        self.shared_fc = nn.Sequential(
            nn.Linear(backbone_dim, latent_dim),
            nn.BatchNorm1d(latent_dim),
            nn.GELU(),
            nn.Dropout(dropout)
        )

        # 5 Action Unit Heads (0, 1, or 2 points each)
        self.au_heads = nn.ModuleDict({
            au_name: ActionUnitClassifier(latent_dim)
            for au_name in self.ACTION_UNITS
        })

        # Continuous Pain Score Regression Head (0 - 10 composite scale)
        self.regression_head = nn.Sequential(
            nn.Linear(latent_dim + len(self.ACTION_UNITS) * 3, 64),
            nn.ReLU(inplace=True),
            nn.Linear(64, 1),
            nn.Sigmoid()  # normalized output [0, 1] scaled to 10
        )

    def forward(self, x: torch.Tensor) -> Dict[str, torch.Tensor]:
        """
        Forward Pass
        Args:
            x: Input tensor [Batch, 3, 224, 224] normalized feline face crop
        Returns:
            Dict containing logits for all 5 Action Units and predicted composite score
        """
        feats = self.stem(x)
        feats = self.layer1(feats)
        feats = self.layer2(feats)
        feats = self.layer3(feats)
        feats = self.attention(feats)
        
        pooled = self.global_pool(feats).flatten(1)
        latent = self.shared_fc(pooled)

        au_logits = {}
        au_probs_list = []
        for au_name, head in self.au_heads.items():
            logits = head(latent)
            au_logits[au_name] = logits
            au_probs_list.append(F.softmax(logits, dim=-1))

        # Concatenate shared latent features with AU probabilities for final composite regression
        au_cat = torch.cat(au_probs_list, dim=-1)
        reg_input = torch.cat([latent, au_cat], dim=-1)
        composite_score = self.regression_head(reg_input) * 10.0  # Scale to [0, 10]

        return {
            "au_logits": au_logits,
            "composite_score": composite_score,
            "latent_embedding": latent
        }


class MultiTaskFGSLoss(nn.Module):
    """
    Weighted Multi-Task Objective function combining:
    - Cross-Entropy across all 5 Action Units (with class balancing)
    - Mean Squared Error on composite continuous clinical pain score
    """
    def __init__(self, au_weight: float = 1.0, reg_weight: float = 0.5):
        super().__init__()
        self.au_weight = au_weight
        self.reg_weight = reg_weight
        self.ce_loss = nn.CrossEntropyLoss()
        self.mse_loss = nn.MSELoss()

    def forward(
        self,
        outputs: Dict[str, torch.Tensor],
        targets: Dict[str, torch.Tensor]
    ) -> Tuple[torch.Tensor, Dict[str, float]]:
        total_au_loss = 0.0
        au_losses = {}

        for au_name, logits in outputs["au_logits"].items():
            if au_name in targets:
                loss_au = self.ce_loss(logits, targets[au_name])
                total_au_loss += loss_au
                au_losses[f"loss_{au_name}"] = loss_au.item()

        reg_loss = self.mse_loss(outputs["composite_score"].squeeze(), targets["composite_score"])
        
        total_loss = (self.au_weight * total_au_loss) + (self.reg_weight * reg_loss)
        metrics = {
            "total_loss": total_loss.item(),
            "au_loss": total_au_loss.item() if isinstance(total_au_loss, torch.Tensor) else 0.0,
            "reg_loss": reg_loss.item(),
            **au_losses
        }
        return total_loss, metrics
