# Chant Guru

Teacher-led, offline-first learning for Sanskrit stotras.

**Working name:** Chant Guru · **Publisher:** GK Digital Apps

**Initial content:** Vishnu Sahasranamam · Section 01

**Current milestone:** CG01A — proposed product foundation and content contract

This repository is independent of ShubaVela. iPhone and iPad are the first target platforms; Android is planned later. The shared, versioned content format is platform-neutral.

## Start here

- [Project status](PROJECT_STATUS.md)
- [Product requirements](Documentation/PRODUCT_REQUIREMENTS.md)
- [Architecture](Documentation/ARCHITECTURE.md)
- [Content alignment protocol](Documentation/CONTENT_ALIGNMENT.md)
- [Roadmap](Documentation/ROADMAP.md)
- [Decisions and open questions](Documentation/DECISIONS.md)

## Foundation verification

```sh
python3 Tests/validate_foundation.py
```

No app code, signing configuration or public distribution content exists at CG01A.
The Section 01 timing catalogue is an **acoustic candidate** only. It is not a transcript, a verified verse count, or approved word-level alignment. The source audio is kept outside Git pending rights and content validation.
