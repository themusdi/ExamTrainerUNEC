"""Dumps the Python QuestionBank reference for selected fixture PDFs.

Run with the project virtualenv:

    .venv/bin/python flutter/tool/pdf_parity/dump_bank_reference.py

For each selected PDF this writes:
  * flutter/test/fixtures/bank_reference/bank_reference.json with preview,
    plain, fingerprint and block metadata for every question;
  * raw RGB crop files under bank_reference/crops/ for every picture block,
    referenced from the JSON (relative to the JSON directory).

The Dart tests compare preview/plain/fingerprint/blocks and the cropped pixels
against this reference. The reference uses the unmodified Python code in
`question_bank.py` (pypdfium2 at scale 2.0).
"""
import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))
from question_bank import Bank  # noqa: E402
import pdf_parser  # noqa: E402

PDF_DIR = ROOT / 'flutter' / 'test' / 'fixtures' / 'pdf'
OUT_DIR = ROOT / 'flutter' / 'test' / 'fixtures' / 'bank_reference'
CROP_DIR = OUT_DIR / 'crops'

SELECTED = {
    'sample_40.pdf': [1, 7, 14, 21, 28, 35, 40],
    'images_formulas.pdf': None,
    'rotations.pdf': None,
}


def dump_pdf(path, selected):
    sha = pdf_parser.file_sha256(str(path))
    questions = pdf_parser.load_questions(
        str(path), sha, tempfile.mkdtemp(), use_cache=False
    )
    bank = Bank(str(path), questions)
    numbers = bank.numbers if selected is None else selected
    output = {'file': path.name, 'sha256': sha, 'questions': {}}
    try:
        for num in numbers:
            stem, opts = bank.load(num)

            def dump_blocks(blocks, side, index_holder):
                result = []
                for block in blocks:
                    kind, value = block
                    if kind == 't':
                        result.append({'k': 't', 'text': value})
                    else:
                        index = index_holder[0]
                        index_holder[0] += 1
                        png_name = f'{path.stem}_q{num}_{side}{index}.rgb'
                        CROP_DIR.mkdir(parents=True, exist_ok=True)
                        (CROP_DIR / png_name).write_bytes(value.tobytes())
                        result.append({
                            'k': 'i',
                            'width': value.width,
                            'height': value.height,
                            'rgb': f'crops/{png_name}',
                        })
                return result

            output['questions'][str(num)] = {
                'preview': bank.preview(num),
                'plain': bank.plain(num),
                'fp': bank.fp(num),
                'stem': dump_blocks(stem, 'stem', [0]),
                'opts': [
                    {
                        'correct': correct,
                        'blocks': dump_blocks(blocks, f'opt{i}', [0]),
                    }
                    for i, (correct, blocks) in enumerate(opts)
                ],
            }
    finally:
        bank.close()
    return output


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    # Remove old crop files so the reference stays reproducible.
    if CROP_DIR.exists():
        for old in CROP_DIR.glob('*.rgb'):
            old.unlink()
    data = {'pdfs': {}}
    for name, selected in SELECTED.items():
        path = PDF_DIR / name
        data['pdfs'][name] = dump_pdf(path, selected)
        entry = data['pdfs'][name]
        images = sum(
            1
            for q in entry['questions'].values()
            for side in [q['stem']] + [o['blocks'] for o in q['opts']]
            for b in side
            if b['k'] == 'i'
        )
        print(f'{name:28s} questions={len(entry["questions"])} images={images}')
    (OUT_DIR / 'bank_reference.json').write_text(
        json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8'
    )


if __name__ == '__main__':
    main()
