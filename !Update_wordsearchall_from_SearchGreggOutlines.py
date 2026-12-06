import json
import shutil
import tkinter as tk
from pathlib import Path
from typing import Any, Iterable, List, Set
from tkinter import ttk, messagebox

BASE = Path(__file__).resolve().parent
VERSIONS = ["ann", "djs", "pre", "sim", "not"]

FALLBACK_ENCODINGS = (
    "utf-8",
    "utf-8-sig",
    "cp1252",
    "latin-1",
)


def read_text_with_fallback(path: Path) -> tuple[str, str]:
    """Read text file with fallback encoding, return (text, encoding_used)."""
    last_err: Exception | None = None
    for enc in FALLBACK_ENCODINGS:
        try:
            with open(path, 'r', encoding=enc) as f:
                data = f.read()
            return data, enc
        except UnicodeDecodeError as e:
            last_err = e
            continue
        except OSError as e:
            raise e
    raise last_err if last_err else RuntimeError(f"Failed to read {path}")


def load_json(path: Path) -> Any:
    """Load JSON from file with fallback encoding."""
    try:
        text, _ = read_text_with_fallback(path)
    except OSError as e:
        raise RuntimeError(f"Failed to read JSON '{path}': {e}")

    try:
        return json.loads(text)
    except json.JSONDecodeError as e:
        raise RuntimeError(f"Failed to parse JSON '{path}': {e}")


def existing_lower_set(entries: List[dict]) -> Set[str]:
    """Extract lowercase text values from wordsearch entries."""
    values: Set[str] = set()
    for obj in entries:
        if isinstance(obj, dict):
            text = obj.get('text')
            if isinstance(text, str):
                normalized = text.strip()
                if normalized:
                    values.add(normalized.lower())
    return values


def extract_texts_from_search_gs(root: Any) -> Iterable[str]:
    """Extract text entries from SearchGreggOutlines JSON structure."""
    if root is None:
        return

    if isinstance(root, list):
        for item in root:
            if not isinstance(item, dict):
                continue
            text = item.get('text')
            if isinstance(text, str):
                normalized = text.strip()
                if normalized:
                    yield normalized
        return

    if isinstance(root, dict):
        for key in ('items', 'entries', 'results', 'words'):
            if key in root:
                yield from extract_texts_from_search_gs(root[key])


def add_new_words(source_words: Iterable[str], wordsearch_entries: List[dict]) -> int:
    """Add new words to wordsearch entries, return count added."""
    existing = existing_lower_set(wordsearch_entries)
    added = 0
    for word in source_words:
        lowered = word.lower()
        if lowered not in existing:
            wordsearch_entries.append({'text': word})
            existing.add(lowered)
            added += 1
    return added


def run(version: str, dry_run: bool, log) -> tuple[int, int]:
    """
    Run the update process for a specific version.
    Returns (words_added, total_entries).
    """
    source_path = BASE / f"{version}Dictionary" / "!searchGreggOutlines.json"
    target_path = BASE / "!wordsearchall.json"
    bak_path = target_path.with_name(target_path.name + ".bak")

    # Load source SearchGreggOutlines.json
    source_root = load_json(source_path)
    source_words = list(extract_texts_from_search_gs(source_root))
    log(f"Extracted {len(source_words)} candidate words from {source_path.name}")

    # Load target wordsearchall.json
    try:
        target_text, enc = read_text_with_fallback(target_path)
        entries = json.loads(target_text)
    except Exception as e:
        raise RuntimeError(f"Failed to load wordsearch JSON: {e}")

    if not isinstance(entries, list):
        raise RuntimeError(f"Wordsearch JSON root is not a list: {target_path}")

    before = len(entries)
    added = add_new_words(source_words, entries)

    if dry_run:
        log(f"DRY RUN: no files changed ({version}).")
    else:
        shutil.copy2(target_path, bak_path)
        log(f"Backup written: {bak_path}")
        target_path.write_text(
            json.dumps(entries, indent=2, ensure_ascii=False) + "\n",
            encoding=enc,
        )
        log(f"Updated: {target_path}")

    log(f"Words in SearchGreggOutlines: {len(source_words)}; words {'to add' if dry_run else 'added'}: {added}")
    log(f"Total entries before: {before}; after: {len(entries)}")
    return added, len(entries)


def main():
    root = tk.Tk()
    root.title("Update !wordsearchall.json from SearchGreggOutlines")
    root.geometry("580x480")

    top = ttk.Frame(root, padding=8)
    top.pack(fill="x")
    
    ttk.Label(top, text="Version:").pack(side="left")
    version = tk.StringVar(value="sim")
    ttk.Combobox(top, textvariable=version, values=VERSIONS,
                 state="readonly", width=6).pack(side="left", padx=6)
    
    dry = tk.BooleanVar(value=False)
    ttk.Checkbutton(top, text="Dry run only", variable=dry).pack(side="left", padx=10)

    out = tk.Text(root, wrap="none")
    out.pack(fill="both", expand=True, padx=8, pady=8)

    def log(msg):
        out.insert("end", msg + "\n")
        out.see("end")
        root.update_idletasks()

    def start():
        out.delete("1.0", "end")
        selected_version = version.get()
        dry_run = dry.get()
        try:
            added, total = run(selected_version, dry_run, log)
        except Exception as ex:
            messagebox.showerror("Error", str(ex))
            log(f"ERROR: {ex}")
        else:
            if dry_run:
                message = f"Dry run complete for {selected_version}.\n0 records written; {added} would be added."
            else:
                message = f"Completed {selected_version}.\n{total} total records; {added} added."
            messagebox.showinfo("Complete", message)

    ttk.Button(top, text="RUN", command=start).pack(side="right")
    root.mainloop()


if __name__ == "__main__":
    main()
