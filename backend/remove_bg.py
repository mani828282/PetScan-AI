from PIL import Image
import os

def convert_black_to_transparent(path_in, path_out):
    img = Image.open(path_in).convert("RGBA")
    data = img.getdata()
    new_data = []
    
    for item in data:
        r, g, b, a = item
        brightness = (r + g + b) / 3.0
        
        # If the pixel is very dark, make it highly transparent
        if brightness < 20:
            new_data.append((r, g, b, 0))
        elif brightness < 80:
            # Smoothly transition alpha based on brightness to preserve the "glow"
            alpha = int(((brightness - 20) / 60.0) * 255)
            new_data.append((r, g, b, alpha))
        else:
            new_data.append((r, g, b, 255))
            
    img.putdata(new_data)
    img.save(path_out, "PNG")
    print(f"Saved optimized transparent logo to {path_out}")

if __name__ == "__main__":
    in_path = r"c:\Users\Abdul Rehman\Desktop\pet\frontend\assets\images\petscan_logo.png"
    out_path = r"c:\Users\Abdul Rehman\Desktop\pet\frontend\assets\images\petscan_logo_clear.png"
    if os.path.exists(in_path):
        convert_black_to_transparent(in_path, out_path)
    else:
        print("Input file not found.")
