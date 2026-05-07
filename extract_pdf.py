import fitz
import os

pdf_path = r"d:\VM's PROJECT\Creations\SyncUp\SyncUp_UI_DesignSystem_v1.0(pdf).pdf"
doc = fitz.open(pdf_path)
out_path = r"d:\VM's PROJECT\Creations\SyncUp\syncmeup\design_system_text.txt"
with open(out_path, "w", encoding="utf-8") as f:
    for i, page in enumerate(doc):
        f.write(f"--- PAGE {i+1} ---\n")
        f.write(page.get_text())
        f.write("\n")
print(f"Done. Written to {out_path}")
