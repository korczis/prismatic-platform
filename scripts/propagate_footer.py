import os
import re

def get_relative_license_path(file_path, root_dir):
    rel_path = os.path.relpath(root_dir, os.path.dirname(file_path))
    if rel_path == ".":
        return "LICENSE.md"
    return os.path.join(rel_path, "LICENSE.md")

def propagate_footer(root_dir):
    footer_pattern = re.compile(r"\n+---?\n+\*\*CONFIDENTIAL AND PROPRIETARY\*\*.*", re.DOTALL | re.IGNORECASE)
    
    for root, dirs, files in os.walk(root_dir):
        # Skip directories
        dirs[:] = [d for d in dirs if d not in {".git", "deps", "_build", "node_modules", "garden"}]
        
        for file in files:
            if file.endswith(".md"):
                file_path = os.path.join(root, file)
                # Skip license files themselves
                if "LICENSE" in file:
                    continue
                
                try:
                    with open(file_path, 'r', encoding='utf-8') as f:
                        content = f.read()
                    
                    rel_path_to_ghl = os.path.relpath(os.path.join(root_dir, "docs/ghl/README.md"), os.path.dirname(file_path))
                    
                    new_footer = (
                        f"\n\n---\n\n"
                        f"**CONFIDENTIAL AND PROPRIETARY**\n"
                        f"*Property of Prismatic Platform. Unauthorized distribution prohibited.*\n\n"
                        f"[GHL License]({rel_path_to_ghl})\n"
                    )
                    
                    if footer_pattern.search(content):
                        new_content = footer_pattern.sub(new_footer, content)
                    else:
                        new_content = content.rstrip() + new_footer
                    
                    if new_content != content:
                        with open(file_path, 'w', encoding='utf-8') as f:
                            f.write(new_content)
                        print(f"Updated: {file_path}")
                except FileNotFoundError:
                    print(f"Skipped (not found): {file_path}")
                except Exception as e:
                    print(f"Error updating {file_path}: {e}")

if __name__ == "__main__":
    root_directory = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    propagate_footer(root_directory)
