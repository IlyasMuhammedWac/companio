import os
import requests
from tqdm import tqdm

def download_model():
    model_url = "https://huggingface.co/microsoft/Phi-3-mini-4k-instruct-gguf/resolve/main/Phi-3-mini-4k-instruct-q4.gguf"
    save_path = "backend/models/phi-3-mini-4k-instruct.Q4_K_M.gguf"
    
    if os.path.exists(save_path):
        print(f"Model already exists at {save_path}")
        return

    os.makedirs(os.path.dirname(save_path), exist_ok=True)
    
    print(f"Downloading model from {model_url}...")
    response = requests.get(model_url, stream=True)
    total_size = int(response.headers.get('content-length', 0))
    
    with open(save_path, 'wb') as file, tqdm(
        desc=save_path,
        total=total_size,
        unit='iB',
        unit_scale=True,
        unit_divisor=1024,
    ) as bar:
        for data in response.iter_content(chunk_size=1024):
            size = file.write(data)
            bar.update(size)

if __name__ == "__main__":
    download_model()
