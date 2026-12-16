"""한국어 문장 다듬기 도우미."""

from __future__ import annotations


def has_final(word: str) -> bool:
    """마지막 글자에 받침이 있나(한글이 아니면 없다고 본다)."""
    if not word:
        return False
    c = ord(word[-1])
    return 0xAC00 <= c <= 0xD7A3 and (c - 0xAC00) % 28 != 0


def josa(word: str, pair: str) -> str:
    """josa("화분", "을/를") → "화분을". pair 는 '받침 있을 때/없을 때'."""
    with_final, without = pair.split("/")
    return word + (with_final if has_final(word) else without)
