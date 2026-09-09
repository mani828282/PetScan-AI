"""
PetScan AI - Machine Learning Research Module
Feline Grimace Scale (FGS) Action Unit Detection & Pain Scoring Engine
"""

from .pet_grimace_net import FGSNet, MultiTaskFGSLoss, SpatialAttentionBlock, ActionUnitClassifier

__all__ = [
    "FGSNet",
    "MultiTaskFGSLoss",
    "SpatialAttentionBlock",
    "ActionUnitClassifier"
]
