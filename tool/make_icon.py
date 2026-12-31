from PIL import Image, ImageDraw

S = 1024
img = Image.new('RGB', (S, S), (12, 74, 58))
d = ImageDraw.Draw(img)
d.ellipse([110, 110, S - 110, S - 110], outline=(243, 221, 162), width=44)
cx = S // 2
d.rounded_rectangle([cx - 70, 240, cx + 70, 560], radius=40, fill=(243, 221, 162))
d.polygon([(cx - 220, 520), (cx + 220, 520), (cx, 760)], fill=(243, 221, 162))
d.polygon([(cx - 45, 410), (cx + 65, 485), (cx - 45, 560)], fill=(12, 74, 58))
img.save('assets/icon/icon.png', optimize=True)
print('icon generated')
