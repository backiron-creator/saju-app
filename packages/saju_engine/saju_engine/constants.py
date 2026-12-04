"""천간·지지 등 고정 상수."""

STEMS = ["갑", "을", "병", "정", "무", "기", "경", "신", "임", "계"]
STEMS_HANJA = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
BRANCHES = ["자", "축", "인", "묘", "진", "사", "오", "미", "신", "유", "술", "해"]
BRANCHES_HANJA = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]

# 월주를 바꾸는 12절(節)의 태양황경. 입춘 315° = 인월 시작.
JIE_LONGITUDES = (315, 345, 15, 45, 75, 105, 135, 165, 195, 225, 255, 285)
IPCHUN_LONGITUDE = 315


def ganzhi_name(index60: int) -> str:
    return STEMS[index60 % 10] + BRANCHES[index60 % 12]


def ganzhi_index(stem: int, branch: int) -> int:
    """천간·지지 번호로 60갑자 번호(0 = 갑자)를 구한다."""
    if (stem - branch) % 2:
        raise ValueError("천간과 지지의 음양이 맞지 않습니다")
    return (6 * stem - 5 * branch) % 60
