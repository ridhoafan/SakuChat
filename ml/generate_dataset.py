"""
Synthetic Indonesian personal finance dataset generator for SakuChat.
Generates balanced, realistic daily Indonesian phrasing across:
  - 3 transaction types: Pengeluaran, Pemasukan, Tabungan
  - 10 categories: Makanan & Minuman, Transportasi, Belanja, Tagihan, Hiburan,
                   Kesehatan, Pendidikan, Lainnya, Pemasukan, Tabungan

Output: ml/dataset_id.csv (columns: raw_text, clean_text, type, category)
"""

from __future__ import annotations

import csv
import random
import re
from pathlib import Path

SEED = 42

# Exact same normalization logic as Dart TextNormalizer
AMOUNT_PATTERN = re.compile(
    r"\b(?:rp\.?\s*)?\d+(?:[.,]\d+)*\s*(?:rb|ribu|k|jt|juta)?\b",
    re.IGNORECASE,
)
SLANG_AMOUNT_PATTERN = re.compile(
    r"\b(?:goceng|ceban|noban|goban|gocap|cepek)\b",
    re.IGNORECASE,
)
DATE_PATTERN = re.compile(
    r"\b(?:kemarin\s+lusa|hari\s+ini|\d+\s+hari\s+lalu|kemarin|tadi|barusan|lusa|besok)\b",
    re.IGNORECASE,
)
NON_WORD_PATTERN = re.compile(r"[^\w\s]", re.UNICODE)
WHITESPACE_PATTERN = re.compile(r"\s+")


def normalize_for_nlp(text: str) -> str:
    """Normalize text identically to Dart's TextNormalizer.normalizeForNlp."""
    s = text.lower().strip()
    s = DATE_PATTERN.sub(" ", s)
    s = SLANG_AMOUNT_PATTERN.sub(" ", s)
    s = AMOUNT_PATTERN.sub(" ", s)
    s = NON_WORD_PATTERN.sub(" ", s)
    s = WHITESPACE_PATTERN.sub(" ", s).strip()
    return s


# Category -> (type, prefixes, core_items, suffixes)
CATEGORY_SPECS: dict[str, tuple[str, list[str], list[str], list[str]]] = {
    "Makanan & Minuman": (
        "Pengeluaran",
        [
            "", "", "", "beli", "jajan", "makan", "minum", "pesan", "order",
            "gofood", "grabfood", "shopeefood", "bungkus", "traktir", "bayar",
        ],
        [
            "es krim", "es krim coklat", "es krim mixue", "kopi", "es kopi susu",
            "kopi kenangan", "janji jiwa", "starbucks", "americano", "latte",
            "cappuccino", "es teh", "es teh manis", "teh tarik", "boba", "matcha",
            "jus alpukat", "jus mangga", "air mineral", "galon aqua", "aqua",
            "bakso", "mie ayam", "mie ayam bakso", "ayam geprek", "nasi padang",
            "nasi goreng", "nasi uduk", "nasi kuning", "warteg", "soto ayam",
            "soto betawi", "sate ayam", "sate padang", "pecel lele", "rawon",
            "rendang", "gado gado", "ketoprak", "bubur ayam", "lontong sayur",
            "martabak manis", "martabak telur", "gorengan", "tahu bulat", "seblak",
            "cilok", "siomay", "batagor", "dimsum", "piscok", "roti bakar",
            "indomie", "mie goreng", "ramen", "sushi", "burger", "pizza",
            "kentang goreng", "kfc", "mcd", "hokben", "richeese", "solaria",
            "sarapan", "makan siang", "makan malam", "cemilan", "snack",
            "kue ulang tahun", "donat", "jco", "breadtalk", "croissant",
            "angkringan", "warkop", "kantin kantor", "kantin kampus",
            "susu uht", "yogurt", "es jeruk", "es kelapa", "wedang jahe",
            "pempek", "tekwan", "gudeg", "ayam bakar", "ikan bakar", "bebek goreng",
            "nasi campur", "capcay", "kwetiau", "bihun goreng", "fuyunghai",
            "nasi telur", "geprek bensu", "chatime", "haus", "fore coffee",
            "tuku", "kopi tuku", "point coffee", "camilan sore", "kopi susu gula aren",
            "ngopi", "ngopi di kafe", "kafe", "cafe", "bakmi", "bakmi gm",
            "pentol", "cireng", "mie gacoan", "sate taichan", "nasi bebek",
            "es campur", "es cendol", "bubur kacang ijo", "risol", "pastel",
            "kebab", "takoyaki", "penyetan", "lalapan", "geprek", "es teh solo",
            "warmindo", "pecel ayam", "nasi rames", "ayam penyet", "soto lamongan",
        ],
        [
            "", "", "", "siang", "malam", "pagi", "sore", "bareng teman",
            "di kantor", "di kampus", "dekat rumah", "enak", "pedas", "dingin",
            "hangat", "2 porsi", "buat makan",
        ],
    ),
    "Transportasi": (
        "Pengeluaran",
        [
            "", "", "", "bayar", "isi", "naik", "order", "pesan", "biaya",
            "ongkos", "top up", "beli",
        ],
        [
            "bensin", "bensin motor", "bensin mobil", "pertalite", "pertamax",
            "bbm", "isi bensin shell", "parkir", "parkir motor", "parkir mobil",
            "parkir mall", "parkir indomaret", "gojek", "goride", "gocar",
            "grab", "grabbike", "grabcar", "maxim", "indrive", "ojol",
            "ojek online", "ojek pangkalan", "transjakarta", "busway", "krl",
            "commuter line", "mrt", "lrt", "angkot", "mikrolet", "damri",
            "tol", "e toll", "etoll", "saldo flazz", "emoney", "brizzi",
            "kartu jaklingko", "tambal ban", "isi angin ban", "servis motor",
            "ganti oli", "ganti oli motor", "cuci motor", "cuci mobil",
            "steam motor", "tiket kereta", "kereta api", "kai", "whoosh",
            "tiket bus", "travel", "shuttle", "tiket pesawat", "taksi",
            "bluebird", "sewa motor", "rental mobil", "helm baru", "spion motor",
            "ban dalam", "kampas rem", "busi motor", "bensin eceran",
            "ongkos pulang", "ongkos berangkat kerja", "ongkos ke kampus",
            "grab ke stasiun", "gojek ke kantor", "parkir stasiun",
            "parkir basement", "isi e money", "ojol pulang", "kereta lokal",
            "bus trans",
        ],
        [
            "", "", "", "pulang", "berangkat", "ke kantor", "ke kampus",
            "ke stasiun", "ke bandara", "pp", "bulanan", "harian", "motor",
        ],
    ),
    "Belanja": (
        "Pengeluaran",
        [
            "", "", "", "belanja", "belanja", "checkout", "co",
            "belanja online", "beli keperluan", "order", "bayar",
        ],
        [
            "belanja bulanan", "belanja mingguan", "indomaret", "alfamart",
            "alfamidi", "alfagift", "klikindomaret", "superindo", "hypermart",
            "transmart", "lottemart", "shopee", "tokopedia", "tokped", "lazada",
            "blibli", "tiktok shop", "checkout shopee", "baju", "beli baju lebaran",
            "kaos", "kemeja", "celana", "celana jeans", "celana bahan", "jaket",
            "hoodie", "sepatu", "sandal", "tas ransel", "dompet", "topi",
            "kaos kaki", "pakaian dalam", "kerudung", "hijab", "gamis",
            "skincare", "sunscreen", "facial wash", "moisturizer", "serum",
            "sabun mandi", "sampo", "shampoo", "pasta gigi", "odol", "sikat gigi",
            "deodoran", "parfum", "handbody", "bedak", "lipstik", "kosmetik",
            "deterjen", "pewangi pakaian", "sabun cuci piring", "tisu",
            "tisu basah", "pembalut", "popok bayi", "diapers",
            "sembako", "beras", "minyak goreng", "gula pasir", "telur",
            "sayur di pasar", "belanja pasar", "buah buahan", "daging ayam",
            "ikan segar", "bumbu dapur", "kecap", "saus", "mie instan dus",
            "sprei", "bantal", "selimut", "handuk", "rak sepatu", "sapu",
            "pel lantai", "lampu led", "stop kontak", "charger hp", "kabel data",
            "casing hp", "tempered glass", "powerbank", "earphone", "headset",
            "mouse wireless", "keyboard", "flashdisk", "botol minum", "tumbler",
            "kotak makan", "wajan", "panci", "gelas", "piring", "perlengkapan mandi",
            "kebutuhan rumah tangga", "minimarket", "supermarket",
        ],
        [
            "", "", "", "di shopee", "di tokped", "di mall", "di pasar",
            "online", "buat rumah", "buat kos", "baru", "promo", "diskon",
        ],
    ),
    "Tagihan": (
        "Pengeluaran",
        [
            "", "", "", "bayar", "beli", "isi", "lunasin", "cicil", "tagihan",
            "iuran", "top up", "perpanjang",
        ],
        [
            "listrik", "token listrik", "pln", "tagihan pln", "listrik bulanan",
            "pdam", "air pam", "tagihan air", "wifi", "wifi rumah", "indihome",
            "biznet", "first media", "myrepublic", "iconnet", "internet rumah",
            "pulsa", "pulsa telkomsel", "pulsa xl", "pulsa indosat", "pulsa tri",
            "paket data", "kuota", "kuota internet", "paket telkomsel", "byu",
            "bpjs", "bpjs kesehatan", "asuransi", "asuransi kesehatan",
            "kos", "kost", "bayar kosan", "sewa kos", "kontrakan", "sewa rumah",
            "sewa apartemen", "ipl apartemen", "service charge",
            "cicilan", "cicilan motor", "cicilan mobil", "cicilan hp", "kpr",
            "cicilan rumah", "paylater", "shopee paylater", "gopaylater",
            "kredivo", "akulaku", "kartu kredit", "tagihan cc",
            "pajak motor", "pajak stnk", "pajak tahunan", "pbb",
            "iuran sampah", "iuran keamanan", "iuran rt", "uang kas rt",
            "biaya admin bank", "admin bulanan", "biaya transfer",
            "gas lpg", "elpiji", "tabung gas", "gas 3kg", "bright gas",
            "langganan icloud", "google one", "domain hosting", "server vps",
            "pascabayar", "halo telkomsel", "bayar indihome", "bayar iuran bpjs",
            "top up gopay", "tagihan wifi",
        ],
        [
            "", "", "", "bulanan", "bulan ini", "rumah", "kos", "kamar",
            "otomatis", "via mbanking", "tepat waktu",
        ],
    ),
    "Hiburan": (
        "Pengeluaran",
        [
            "", "", "", "bayar", "beli", "langganan", "main", "nonton", "sewa",
            "tiket", "top up", "booking",
        ],
        [
            "bioskop", "tiket xxi", "tiket cgv", "tiket cinepolis", "nonton film",
            "popcorn bioskop", "netflix", "spotify", "spotify premium",
            "youtube premium", "disney hotstar", "viu", "vidio premier", "hbo go",
            "apple music", "canva pro", "game", "top up ml", "diamond ml",
            "mobile legends", "valorant", "free fire", "pubg", "genshin impact",
            "steam wallet", "ps plus", "playstation", "nintendo", "roblox",
            "karaoke", "billiard", "bowling", "timezone", "warnet", "rental ps",
            "konser", "tiket konser", "festival musik", "pameran seni",
            "wisata", "tiket masuk wisata", "pantai", "dufan", "ancol", "taman safari",
            "kebun binatang", "waterboom", "kolam renang", "staycation",
            "hotel", "villa", "glamping", "camping", "jalan jalan", "liburan",
            "healing", "nongkrong", "kafe aesthetic", "board game",
            "komik", "manga", "novel", "action figure", "lego", "gunpla",
            "pancing", "alat pancing", "futsal", "sewa lapangan futsal",
            "badminton", "gor bulutangkis", "shuttlecock", "gym", "membership gym",
            "fitness", "pilates", "yoga", "padel", "lari marathon",
            "nonton konser", "main billiard", "sewa ps",
        ],
        [
            "", "", "", "weekend", "bareng teman", "sama pacar", "bulanan",
            "malam minggu", "seru", "hobi",
        ],
    ),
    "Kesehatan": (
        "Pengeluaran",
        [
            "", "", "", "beli", "bayar", "periksa", "ke", "berobat", "tebus",
            "cek", "biaya",
        ],
        [
            "obat", "beli obat", "apotek", "kimia farma", "apotek k24", "guardian",
            "watsons", "dokter", "dokter umum", "dokter spesialis", "dokter gigi",
            "scaling gigi", "tambal gigi", "cabut gigi", "behel", "klinik",
            "puskesmas", "rumah sakit", "igd", "rawat jalan", "resep dokter",
            "vitamin", "vitamin c", "vitamin d", "multivitamin", "suplemen",
            "imboost", "enervon c", "redoxon", "paracetamol", "panadol",
            "bodrex", "tolak angin", "antangin", "obat batuk", "obat flu",
            "obat maag", "promag", "mylanta", "diapet", "oralit", "obat alergi",
            "obat tetes mata", "insto", "salep kulit", "minyak kayu putih",
            "freshcare", "koyo", "salonpas", "plester", "hansaplast", "betadine",
            "alkohol antiseptik", "masker medis", "hand sanitizer", "termometer",
            "kacamata", "lensa kacamata", "optik", "softlens", "cairan softlens",
            "cek lab", "tes darah", "medical checkup", "rontgen", "usg",
            "fisioterapi", "terapi", "pijat refleksi", "urut keseleo", "bekam",
            "vaksin", "imunisasi", "rapid test", "konsultasi halodoc", "alodokter",
            "beli paracetamol", "cek kesehatan", "beli vitamin",
        ],
        [
            "", "", "", "di apotek", "di klinik", "di rs", "buat flu",
            "buat demam", "rutin", "keluarga",
        ],
    ),
    "Pendidikan": (
        "Pengeluaran",
        [
            "", "", "", "beli", "bayar", "daftar", "biaya", "cetak", "print",
        ],
        [
            "buku", "buku pelajaran", "buku kuliah", "buku pemrograman", "ebook",
            "fotokopi", "fotocopy", "print tugas", "print makalah", "print skripsi",
            "jilid skripsi", "jilid spiral", "alat tulis", "atk", "pulpen",
            "pensil", "penghapus", "buku tulis", "binder", "kertas hvs", "spidol",
            "stabilo", "map plastik", "kalkulator ilmiah", "kursus", "les",
            "les bahasa inggris", "les privat", "bimbel", "ruangguru", "zenius",
            "bootcamp", "kelas online", "udemy", "coursera", "dicoding",
            "buildwithangga", "skill academy", "webinar", "workshop", "seminar",
            "ukt", "spp", "uang kuliah", "uang sekolah", "uang gedung",
            "uang buku sekolah", "biaya pendaftaran", "pendaftaran ujian",
            "tes toefl", "ujian ielts", "sertifikasi", "biaya wisuda", "toga",
            "modul belajar", "diktat kuliah", "penelitian skripsi", "materi kuliah",
            "jurnal ilmiah", "grammarly", "chatgpt plus belajar", "les musik",
            "les renang anak", "seragam sekolah", "iuran komite sekolah",
            "bayar les",
        ],
        [
            "", "", "", "semester ini", "kuliah", "sekolah", "online",
            "untuk ujian", "tugas akhir", "belajar",
        ],
    ),
    "Lainnya": (
        "Pengeluaran",
        [
            "", "", "", "bayar", "kasih", "kirim", "beli", "biaya", "buat",
        ],
        [
            "sedekah", "infaq", "infak", "zakat", "zakat fitrah", "donasi",
            "sumbangan", "amal", "kotak amal", "wakaf", "santunan",
            "kondangan", "amplop nikahan", "amplop kondangan", "kado ultah",
            "kado ulang tahun", "hadiah teman", "kado wisuda", "bunga papan",
            "tip kurir", "tip satpam", "kasih pengamen", "kasih pak ogah",
            "kasih orang tua", "kirim uang ortu", "kiriman buat ibu",
            "jajan adik", "uang saku adik", "patungan", "patungan acara",
            "bayar utang", "lunasi utang teman", "ganti uang teman",
            "materai", "meterai", "biaya notaris", "legalisir", "buat paspor",
            "perpanjang sim", "ongkir", "kirim paket", "jne", "jnt", "sicepat",
            "anteraja", "pos indonesia", "paxel", "packing kayu",
            "laundry", "cuci baju", "laundry kiloan", "dry clean", "setrika",
            "potong rambut", "barbershop", "pangkas rambut", "cukur rambut",
            "salon", "creambath", "manicure", "servis hp", "servis laptop",
            "ganti lcd hp", "ganti baterai hp", "jahit baju", "vermak levis",
            "sol sepatu", "duplikat kunci", "pakan kucing", "pasir kucing",
            "grooming kucing", "dokter hewan", "pakan ikan", "tanaman hias",
            "denda telat", "biaya tak terduga", "pengeluaran mendadak",
            "beli pakan kucing",
        ],
        [
            "", "", "", "teman", "keluarga", "kantor", "hari ini", "mendadak",
            "rutin", "sekali",
        ],
    ),
    "Pemasukan": (
        "Pemasukan",
        [
            "", "", "", "dapat", "dapet", "terima", "masuk", "hasil", "uang",
            "transferan", "dibayar", "cair",
        ],
        [
            "gaji", "gajian", "gaji bulanan", "gaji pokok", "gaji kantor",
            "gaji pertama", "thr", "tunjangan hari raya", "bonus", "bonus tahunan",
            "bonus kinerja", "bonus proyek", "insentif", "komisi", "komisi penjualan",
            "komisi affiliate", "shopee affiliate", "tiktok affiliate",
            "freelance", "proyek freelance", "project web", "project aplikasi",
            "bayaran desain", "bayaran ngoding", "bayaran editing", "fee konsultan",
            "honor", "honor ngajar", "honor narasumber", "honor MC", "fee artikel",
            "uang saku", "uang jajan dari ortu", "kiriman ortu", "kiriman ibu",
            "kiriman ayah", "dikasih orang tua", "dikasih nenek", "angpao",
            "amplop lebaran", "hadiah ulang tahun", "menang lomba", "hadiah kuis",
            "cashback", "cashback gopay", "cashback ovo", "cashback shopee",
            "cashback kartu kredit", "jual barang bekas", "jual hp lama",
            "jual baju preloved", "jual laptop bekas", "hasil jualan",
            "omzet jualan", "omzet warung", "omzet toko", "profit usaha",
            "keuntungan dagang", "bagi hasil usaha", "pendapatan toko",
            "dividen", "dividen saham", "bunga deposito", "bunga tabungan",
            "kupon sbn", "kupon ori", "imbal hasil reksadana", "cuan saham",
            "refund", "pengembalian dana", "refund tiket", "refund shopee",
            "dibayar utang", "pelunasan piutang", "teman bayar utang",
            "uang lembur", "overtime", "uang makan kantor", "uang transport kantor",
            "reimburse", "reimburse kantor", "klaim asuransi", "beasiswa",
            "uang beasiswa", "stipend", "pemasukan tambahan", "side hustle",
            "pendapatan youtube", "adsense", "royalti buku", "sewa kontrakan masuk",
            "dapat transferan proyek", "reimburse kantor cair", "gaji freelance",
        ],
        [
            "", "", "", "bulan ini", "dari kantor", "dari klien", "dari teman",
            "masuk rekening", "tunai", "transfer", "alhamdulillah",
        ],
    ),
    "Tabungan": (
        "Tabungan",
        [
            "", "", "", "nabung", "menabung", "tabung", "sisihin", "sisihkan",
            "simpan", "setor", "masukin", "masuk", "isi", "transfer ke",
            "pindah ke", "alokasi",
        ],
        [
            "tabungan", "celengan", "celengan rumah", "celengan target",
            "tabungan rutin", "tabungan harian", "tabungan mingguan",
            "tabungan bulanan", "tabungan masa depan", "tabungan pribadi",
            "dana darurat", "tabungan darurat", "emergency fund",
            "beli laptop", "nabung beli laptop", "laptop baru", "macbook",
            "beli hp", "hp baru", "iphone", "beli motor", "dp motor",
            "beli mobil", "beli rumah", "dp rumah", "renovasi rumah",
            "nikah", "dana nikah", "wedding fund", "biaya nikah",
            "liburan", "nabung liburan", "liburan bali", "liburan jepang",
            "traveling", "umroh", "dana umroh", "tabungan haji", "naik haji",
            "beli sepatu", "beli kamera", "rakit pc", "ps5", "beli gitar",
            "dana pendidikan", "biaya kuliah", "kuliah s2", "dana pensiun",
            "beli emas", "nabung emas", "tabungan emas", "pegadaian emas",
            "logam mulia", "antam", "reksadana", "reksadana pasar uang",
            "top up bibit", "bareksa", "ajaib", "dca saham", "nabung saham",
            "deposito", "kantong jago", "blu saving", "seabank tabungan",
            "rekening tabungan", "tabungan qurban", "dana qurban",
            "tabungan lebaran", "nabung buat konser", "nabung ganti ban",
            "nabung servis", "tabungan kesehatan", "tabungan anak",
            "nabung umroh", "sisihin buat beli motor", "nabung nikah",
        ],
        [
            "", "", "", "buat masa depan", "rutin", "bulan ini", "minggu ini",
            "hari ini", "di celengan", "di bank", "pelan pelan", "target",
        ],
    ),
}

SAMPLE_AMOUNTS = [
    "4rb", "5rb", "10rb", "12rb", "15rb", "20rb", "25rb", "30rb", "35rb",
    "50rb", "75rb", "100k", "150rb", "200k", "250rb", "350rb", "500rb",
    "750k", "1jt", "1.5jt", "2,5jt", "3jt", "5jt", "15000", "Rp25.000",
]

DATE_HINTS = ["", "", "", "", "tadi", "kemarin", "hari ini", "barusan", "2 hari lalu"]


def generate_rows(target_per_category: int = 420) -> list[dict[str, str]]:
    rng = random.Random(SEED)
    rows: list[dict[str, str]] = []

    for category, (tx_type, prefixes, items, suffixes) in CATEGORY_SPECS.items():
        seen_clean: set[str] = set()
        cat_rows: list[dict[str, str]] = []

        # 1. Always include every bare core item cleanly + at least 1 varied phrasing
        #    so core vocabulary isn't completely OOV in the 80/20 holdout split.
        for item in items:
            if category == "Tabungan" and not any(
                kw in item
                for kw in (
                    "nabung",
                    "tabung",
                    "celengan",
                    "darurat",
                    "emergency",
                    "emas",
                    "antam",
                    "reksadana",
                    "bibit",
                    "bareksa",
                    "ajaib",
                    "dca",
                    "deposito",
                    "jago",
                    "blu saving",
                    "seabank",
                    "fund",
                    "sisihin",
                )
            ):
                phrase = f"nabung {item}"
            else:
                phrase = item

            amt = rng.choice(SAMPLE_AMOUNTS)
            raw = f"{phrase} {amt}"
            clean = normalize_for_nlp(raw)
            if clean and clean not in seen_clean:
                seen_clean.add(clean)
                cat_rows.append(
                    {
                        "raw_text": raw,
                        "clean_text": clean,
                        "type": tx_type,
                        "category": category,
                    }
                )

            # Add 1 extra variation for every core item
            non_empty_prefixes = [p for p in prefixes if p]
            non_empty_suffixes = [s for s in suffixes if s]
            var_prefix = rng.choice(non_empty_prefixes) if non_empty_prefixes else ""
            if var_prefix and item.startswith(var_prefix):
                var_prefix = ""
            if category == "Tabungan" and not any(
                kw in f"{var_prefix} {item}"
                for kw in (
                    "nabung", "menabung", "tabung", "celengan", "sisihin",
                    "sisihkan", "simpan", "setor", "masukin", "darurat",
                    "emergency", "emas", "reksadana", "bibit", "bareksa",
                    "ajaib", "dca", "deposito", "jago", "blu saving",
                    "seabank", "alokasi", "fund",
                )
            ):
                var_prefix = rng.choice(
                    ["nabung", "tabung", "sisihin", "sisihkan", "celengan", "simpan buat"]
                )
            var_suffix = rng.choice(non_empty_suffixes) if non_empty_suffixes else ""
            var_parts = [p for p in [var_prefix, item, var_suffix] if p]
            if len(var_parts) == 1:
                var_raw = f"{var_parts[0]} {rng.choice(SAMPLE_AMOUNTS)}"
            else:
                var_raw = " ".join(var_parts) + f" {rng.choice(SAMPLE_AMOUNTS)}"
            var_clean = normalize_for_nlp(var_raw)
            if var_clean and var_clean not in seen_clean:
                seen_clean.add(var_clean)
                cat_rows.append(
                    {
                        "raw_text": var_raw,
                        "clean_text": var_clean,
                        "type": tx_type,
                        "category": category,
                    }
                )

        # 2. Generate realistic combinations up to target_per_category
        attempts = 0
        while len(cat_rows) < target_per_category and attempts < target_per_category * 20:
            attempts += 1
            prefix = rng.choice(prefixes)
            item = rng.choice(items)
            suffix = rng.choice(suffixes)
            date_hint = rng.choice(DATE_HINTS)
            amt = rng.choice(SAMPLE_AMOUNTS)

            # Avoid duplicate leading word like "nabung nabung beli laptop"
            if prefix and item.startswith(prefix):
                prefix = ""

            # For Tabungan items without an explicit saving keyword, guarantee
            # a savings verb prefix so semantics stay unambiguous.
            if category == "Tabungan" and not any(
                kw in f"{prefix} {item}"
                for kw in (
                    "nabung",
                    "menabung",
                    "tabung",
                    "celengan",
                    "sisihin",
                    "sisihkan",
                    "simpan",
                    "setor",
                    "masukin",
                    "darurat",
                    "emergency",
                    "emas",
                    "reksadana",
                    "bibit",
                    "bareksa",
                    "ajaib",
                    "dca",
                    "deposito",
                    "jago",
                    "blu saving",
                    "seabank",
                    "alokasi",
                    "fund",
                )
            ):
                prefix = rng.choice(
                    ["nabung", "tabung", "sisihin", "sisihkan", "celengan", "simpan buat"]
                )

            parts = [p for p in [date_hint, prefix, item, suffix] if p]
            # Place amount mostly at the end, sometimes at the start
            if rng.random() < 0.85:
                raw = " ".join(parts) + f" {amt}"
            else:
                raw = f"{amt} " + " ".join(parts)

            clean = normalize_for_nlp(raw)
            if clean and clean not in seen_clean:
                seen_clean.add(clean)
                cat_rows.append(
                    {
                        "raw_text": raw,
                        "clean_text": clean,
                        "type": tx_type,
                        "category": category,
                    }
                )

        rows.extend(cat_rows)

    # Extra high-priority canonical examples (weighted naturally by realistic variations)
    canonical_extras = [
        ("es krim 4rb", "Pengeluaran", "Makanan & Minuman"),
        ("beli es krim 4rb", "Pengeluaran", "Makanan & Minuman"),
        ("gajian 100k", "Pemasukan", "Pemasukan"),
        ("gajian bulan ini 5jt", "Pemasukan", "Pemasukan"),
        ("nabung beli laptop 250rb", "Tabungan", "Tabungan"),
        ("nabung laptop 250rb", "Tabungan", "Tabungan"),
        ("kopi 15rb", "Pengeluaran", "Makanan & Minuman"),
        ("parkir 2rb", "Pengeluaran", "Transportasi"),
    ]
    for raw, tx_type, category in canonical_extras:
        clean = normalize_for_nlp(raw)
        rows.append(
            {
                "raw_text": raw,
                "clean_text": clean,
                "type": tx_type,
                "category": category,
            }
        )

    rng.shuffle(rows)
    return rows


def main() -> None:
    out_path = Path(__file__).resolve().parent / "dataset_id.csv"
    rows = generate_rows(target_per_category=420)
    with out_path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(
            f, fieldnames=["raw_text", "clean_text", "type", "category"]
        )
        writer.writeheader()
        writer.writerows(rows)

    counts: dict[str, int] = {}
    for r in rows:
        counts[r["category"]] = counts.get(r["category"], 0) + 1
    print(f"Generated {len(rows)} rows -> {out_path}")
    for cat, cnt in sorted(counts.items()):
        print(f"  {cat:<20}: {cnt}")


if __name__ == "__main__":
    main()
