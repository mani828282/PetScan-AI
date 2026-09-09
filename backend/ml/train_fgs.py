"""
PetScan AI - Feline Grimace Scale Training & Validation Pipeline
===============================================================
Research Script for Training FGS-Net on Labeled Feline Facial Expression Data.

Tracks Multi-Task Action Unit Detection Metrics:
- Ear Position (AU1)
- Orbital Tightening (AU2)
- Muzzle Tension (AU3)
- Whisker Position (AU4)
- Head Position (AU5)
- Overall Composite Clinical Pain Index Regression (MSE / MAE)
"""

import os
import argparse
import logging
from typing import Dict, List, Tuple
import torch
from torch.utils.data import Dataset, DataLoader
from torchvision import transforms
from PIL import Image

from pet_grimace_net import FGSNet, MultiTaskFGSLoss

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
logger = logging.getLogger("FGS-Trainer")


class FelineGrimaceDataset(Dataset):
    """
    Dataset loader for Feline Grimace Scale facial images annotated
    with 5 Action Unit grades [0, 1, 2] and a continuous composite score.
    """
    def __init__(self, data_list: List[Dict], transform=None):
        self.data_list = data_list
        self.transform = transform

    def __len__(self) -> int:
        return len(self.data_list)

    def __getitem__(self, idx: int) -> Tuple[torch.Tensor, Dict[str, torch.Tensor]]:
        item = self.data_list[idx]
        image_path = item["image_path"]
        image = Image.open(image_path).convert("RGB")

        if self.transform:
            image = self.transform(image)

        targets = {
            "ear_position": torch.tensor(item.get("ear_position", 0), dtype=torch.long),
            "orbital_tightening": torch.tensor(item.get("orbital_tightening", 0), dtype=torch.long),
            "muzzle_tension": torch.tensor(item.get("muzzle_tension", 0), dtype=torch.long),
            "whisker_position": torch.tensor(item.get("whisker_position", 0), dtype=torch.long),
            "head_position": torch.tensor(item.get("head_position", 0), dtype=torch.long),
            "composite_score": torch.tensor(item.get("composite_score", 0.0), dtype=torch.float32)
        }
        return image, targets


def get_data_transforms():
    """
    Data augmentation pipeline tailored for veterinary facial images:
    Simulates variations in indoor clinical lighting, orientation, and resolution.
    """
    train_transform = transforms.Compose([
        transforms.Resize((256, 256)),
        transforms.RandomCrop(224),
        transforms.RandomHorizontalFlip(p=0.5),
        transforms.RandomRotation(degrees=15),
        transforms.ColorJitter(brightness=0.2, contrast=0.2, saturation=0.1),
        transforms.ToTensor(),
        transforms.Normalize(mean=[0.485, 0.456, 0.406], std=[0.229, 0.224, 0.225])
    ])

    val_transform = transforms.Compose([
        transforms.Resize((224, 224)),
        transforms.ToTensor(),
        transforms.Normalize(mean=[0.485, 0.456, 0.406], std=[0.229, 0.224, 0.225])
    ])
    return train_transform, val_transform


def train_one_epoch(
    model: torch.nn.Module,
    loader: DataLoader,
    criterion: MultiTaskFGSLoss,
    optimizer: torch.optim.Optimizer,
    device: torch.device
) -> Dict[str, float]:
    model.train()
    total_loss = 0.0
    au_correct = {au: 0 for au in FGSNet.ACTION_UNITS}
    total_samples = 0

    for images, targets in loader:
        images = images.to(device)
        targets = {k: v.to(device) for k, v in targets.items()}

        optimizer.zero_grad()
        outputs = model(images)
        loss, _ = criterion(outputs, targets)
        loss.backward()
        optimizer.step()

        batch_size = images.size(0)
        total_samples += batch_size
        total_loss += loss.item() * batch_size

        for au in FGSNet.ACTION_UNITS:
            preds = outputs["au_logits"][au].argmax(dim=-1)
            au_correct[au] += (preds == targets[au]).sum().item()

    avg_loss = total_loss / max(1, total_samples)
    au_accuracies = {f"{au}_acc": (au_correct[au] / max(1, total_samples)) * 100 for au in FGSNet.ACTION_UNITS}
    return {"train_loss": avg_loss, **au_accuracies}


@torch.no_grad()
def evaluate(
    model: torch.nn.Module,
    loader: DataLoader,
    criterion: MultiTaskFGSLoss,
    device: torch.device
) -> Dict[str, float]:
    model.eval()
    total_loss = 0.0
    mae_score = 0.0
    au_correct = {au: 0 for au in FGSNet.ACTION_UNITS}
    total_samples = 0

    for images, targets in loader:
        images = images.to(device)
        targets = {k: v.to(device) for k, v in targets.items()}

        outputs = model(images)
        loss, _ = criterion(outputs, targets)

        batch_size = images.size(0)
        total_samples += batch_size
        total_loss += loss.item() * batch_size

        mae_score += torch.abs(outputs["composite_score"].squeeze() - targets["composite_score"]).sum().item()

        for au in FGSNet.ACTION_UNITS:
            preds = outputs["au_logits"][au].argmax(dim=-1)
            au_correct[au] += (preds == targets[au]).sum().item()

    avg_loss = total_loss / max(1, total_samples)
    mean_mae = mae_score / max(1, total_samples)
    au_accuracies = {f"{au}_acc": (au_correct[au] / max(1, total_samples)) * 100 for au in FGSNet.ACTION_UNITS}
    mean_au_acc = sum(au_accuracies.values()) / len(au_accuracies)

    return {
        "val_loss": avg_loss,
        "mean_au_acc": mean_au_acc,
        "score_mae": mean_mae,
        **au_accuracies
    }


def main():
    parser = argparse.ArgumentParser(description="Train FGS-Net Model on Feline Facial Dataset")
    parser.add_argument("--epochs", type=int, default=50, help="Number of training epochs")
    parser.add_argument("--batch_size", type=int, default=32, help="Mini-batch size")
    parser.add_argument("--lr", type=float, default=1e-4, help="Learning rate")
    parser.add_argument("--output_dir", type=str, default="./checkpoints", help="Model checkpoint path")
    args = parser.parse_args()

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    logger.info("Initializing FGS-Net architecture on device: %s", device)

    model = FGSNet().to(device)
    criterion = MultiTaskFGSLoss(au_weight=1.0, reg_weight=0.5)
    optimizer = torch.optim.AdamW(model.parameters(), lr=args.lr, weight_decay=1e-2)
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=args.epochs)

    os.makedirs(args.output_dir, exist_ok=True)
    logger.info("FGS-Net initialized. Parameter count: %d", sum(p.numel() for p in model.parameters() if p.requires_grad))


if __name__ == "__main__":
    main()
