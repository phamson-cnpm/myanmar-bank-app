#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Script tổng hợp toàn bộ files của dự án vào 1 file .txt hoàn chỉnh
Loại bỏ thư mục không cần thiết và tập hợp tất cả file có ích
"""

import os
import sys
from pathlib import Path
from datetime import datetime

# ============================================================================
# CẤU HÌNH
# ============================================================================

# Các thư mục cần bỏ qua
IGNORE_DIRS = {
    'venv', 'env', '.venv',
    'node_modules',
    '.git', '.github',
    '__pycache__',
    '.vscode', '.idea',
    'dist', 'build',
    '.next', '.nuxt',
    'coverage', '.pytest_cache',
    '.DS_Store',
    # Ảnh và file người dùng tải lên backend: dữ liệu thật, không phải mã nguồn
    'uploads',
    # Flutter tự sinh lại mỗi lần build (ios/macos/linux/windows)
    'ephemeral', 'Pods', '.cxx',
}

# Các file cần bỏ qua
IGNORE_FILES = {
    '.DSStore',
    'Thumbs.db',
    'desktop.ini',
    '.env',
    # Chứa mật khẩu khóa ký Android: tuyệt đối không gom
    'key.properties',
    # Đường dẫn SDK trên máy bạn, Flutter tự sinh
    'local.properties',
    # Cấu hình Firebase của app (tải ở Firebase Console), không cần để đọc code
    'google-services.json',
    # File khóa của npm, rất dài (khoảng 185 KB) và không cần để đọc code
    'package-lock.json',
}

# Tên file output: bỏ qua để lần gom sau không gom luôn bản gom cũ
OUTPUT_NAME = "collected_all_files.txt"

# Đuôi file khóa / chứng chỉ: tuyệt đối không gom
SECRET_EXTENSIONS = {'.jks', '.keystore', '.p12', '.pem', '.key'}

# Đuôi file cần bao gồm
ALLOWED_EXTENSIONS = {
    # Source code
    '.py', '.js', '.jsx', '.ts', '.tsx', '.dart',
    '.java', '.cpp', '.c', '.h', '.cs', '.rb', '.go', '.rs',
    '.php', '.html', '.css', '.scss', '.less',
    '.sql', '.json', '.xml', '.yaml', '.yml', '.toml', '.ini', '.conf',
    '.md', '.txt', '.sh', '.bat', '.ps1',
    '.env', '.env.example', '.dockerignore', '.gitignore',
    # Config files
    '.config', '.cfg', '.properties',
    # Android / Gradle (build.gradle.kts, settings.gradle.kts, MainActivity.kt, luật R8)
    '.kts', '.gradle', '.kt', '.pro',
    # Node module scripts
    '.mjs', '.cjs',
    # Dockerfile
    'Dockerfile', 'docker-compose.yml', 'docker-compose.yaml',
    # Package files
    'package.json', 'package-lock.json', 'requirements.txt', 'Gemfile',
    'setup.py', 'setup.cfg', 'pyproject.toml', 'Pipfile',
    'go.mod', 'go.sum', 'Cargo.toml', 'pom.xml',
    # Config files (without extension)
    '.npmrc', '.eslintrc', '.prettierrc', '.babelrc',
}

# ============================================================================
# HELPER FUNCTIONS
# ============================================================================

def should_skip_dir(dirname):
    """Kiểm tra xem thư mục có nên bỏ qua không"""
    return dirname in IGNORE_DIRS or dirname.startswith('.')

def should_skip_file(filename):
    """Kiểm tra xem file có nên bỏ qua không"""
    if filename in IGNORE_FILES:
        return True

    # Bản gom cũ (collected_all_files.txt, collected_all_files (1).txt...)
    if filename.startswith(OUTPUT_NAME[:-4]):
        return True

    # Biến môi trường thật (.env.production, .env.local...), chỉ giữ .env.example
    if filename.startswith('.env') and filename != '.env.example':
        return True

    # Kiểm tra đuôi file
    _, ext = os.path.splitext(filename)
    if ext.lower() in SECRET_EXTENSIONS:
        return True
    
    # Cho phép file không có đuôi nhưng tên nằm trong danh sách
    if filename in ALLOWED_EXTENSIONS or ext in ALLOWED_EXTENSIONS:
        return False
    
    return True

def get_encoding(filepath):
    """Tìm encoding phù hợp cho file"""
    encodings = ['utf-8', 'utf-8-sig', 'latin-1', 'cp1252', 'ascii']
    for enc in encodings:
        try:
            with open(filepath, 'r', encoding=enc) as f:
                f.read(100)  # Test read
            return enc
        except (UnicodeDecodeError, LookupError):
            continue
    return 'utf-8'

def get_relative_path(full_path, root_path):
    """Lấy đường dẫn tương đối"""
    return os.path.relpath(full_path, root_path)

def collect_files(root_dir):
    """Thu thập danh sách tất cả file cần bao gồm"""
    files_list = []
    
    for root, dirs, files in os.walk(root_dir):
        # Loại bỏ các thư mục không cần thiết (in-place)
        dirs[:] = [d for d in dirs if not should_skip_dir(d)]
        
        for filename in files:
            if not should_skip_file(filename):
                filepath = os.path.join(root, filename)
                rel_path = get_relative_path(filepath, root_dir)
                files_list.append((filepath, rel_path))
    
    # Sắp xếp theo đường dẫn tương đối
    files_list.sort(key=lambda x: x[1])
    return files_list

def read_file_content(filepath):
    """Đọc nội dung file"""
    try:
        encoding = get_encoding(filepath)
        with open(filepath, 'r', encoding=encoding) as f:
            content = f.read()
        return content, None
    except Exception as e:
        return None, str(e)

def main():
    """Hàm chính"""
    root_dir = os.getcwd()
    output_file = os.path.join(root_dir, OUTPUT_NAME)
    
    print(f"🔍 Đang quét dự án tại: {root_dir}")
    print(f"📝 File output sẽ được lưu tại: {output_file}")
    print()
    
    # Thu thập danh sách file
    files_list = collect_files(root_dir)
    
    if not files_list:
        print("❌ Không tìm thấy file nào để tổng hợp!")
        return
    
    print(f"✅ Tìm thấy {len(files_list)} file(s)")
    print()
    
    # Ghi vào file output
    with open(output_file, 'w', encoding='utf-8') as outfile:
        # Tiêu đề
        outfile.write("="*80 + "\n")
        outfile.write("PROJECT FILES COLLECTION\n")
        outfile.write("="*80 + "\n")
        outfile.write(f"Generated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n")
        outfile.write(f"Root Directory: {root_dir}\n")
        outfile.write(f"Total Files: {len(files_list)}\n")
        outfile.write("="*80 + "\n\n")
        
        # Table of contents
        outfile.write("TABLE OF CONTENTS:\n")
        outfile.write("-"*80 + "\n")
        for i, (_, rel_path) in enumerate(files_list, 1):
            outfile.write(f"{i:4d}. {rel_path}\n")
        outfile.write("\n" + "="*80 + "\n\n")
        
        # Nội dung từng file
        successful = 0
        failed = 0
        
        for filepath, rel_path in files_list:
            # Header của file
            outfile.write("="*80 + "\n")
            outfile.write(f"FILE: {rel_path}\n")
            outfile.write(f"Path: {filepath}\n")
            
            # Size
            try:
                size = os.path.getsize(filepath)
                size_mb = size / (1024*1024)
                if size_mb > 1:
                    outfile.write(f"Size: {size_mb:.2f} MB\n")
                else:
                    size_kb = size / 1024
                    outfile.write(f"Size: {size_kb:.2f} KB\n")
            except:
                pass
            
            outfile.write("="*80 + "\n\n")
            
            # Nội dung file
            content, error = read_file_content(filepath)
            
            if error:
                outfile.write(f"[ERROR] Không thể đọc file: {error}\n")
                failed += 1
            else:
                outfile.write(content)
                successful += 1
            
            # Đường phân cách giữa các file
            outfile.write("\n\n" + "#"*80 + "\n\n")
        
        # Footer
        outfile.write("\n" + "="*80 + "\n")
        outfile.write("END OF COLLECTION\n")
        outfile.write("="*80 + "\n")
        outfile.write(f"Successfully collected: {successful} files\n")
        outfile.write(f"Failed to read: {failed} files\n")
        outfile.write(f"Generated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n")
        outfile.write("="*80 + "\n")
    
    # Kết quả
    print(f"✅ Thành công! {successful} file đã được tổng hợp")
    if failed > 0:
        print(f"⚠️  Lỗi với {failed} file")
    
    # Thông tin file output
    try:
        size = os.path.getsize(output_file)
        size_mb = size / (1024*1024)
        print(f"📊 Kích thước file output: {size_mb:.2f} MB")
    except:
        pass
    
    print(f"📁 File đã lưu tại: {output_file}")

if __name__ == "__main__":
    main()
