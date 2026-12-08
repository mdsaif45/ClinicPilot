# ClinicPilot — Clinical Case Engine & Homeopathic Synthesis

> **Clinical Architecture Manual: The 18-Section Case Taking Engine, Prescription Capture & Follow-Up Models**

---

## 1. The Homeopathic Clinical Paradigm

Classical homeopathy treats the diseased human individual rather than an isolated diagnosis. Under the foundational canon of Samuel Hahnemann's *Organon of Medicine* (§153), curative prescription relies upon discovering the **Simillimum**—the single dynamized medicinal substance whose experimental provings in healthy humans most closely mirror the totality of the patient's characteristic symptoms (*Similia Similibus Curentur*).

To capture this totality without data fragmentation, ClinicPilot implements a structured **18-Section Clinical Case Engine**. The engine is an *authoring and record* system: it captures, validates and persists what the physician observes. It does **not** compute a prescription — there is no repertory database and no remedy-ranking algorithm in the app (see §3).

The 18 section titles below are exactly those declared in `_sectionTitles` of [`lib/features/clinical/presentation/master_case_taking_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/clinical/presentation/master_case_taking_screen.dart).

```mermaid
graph TD
    subgraph "18-Section Homeopathic Case Taking Architecture"
        S1["1. Identification"]
        S2["2. Chief Complaints"]
        S3["3. Other Complaints"]
        S4["4. HPI"]
        S5["5. Past History"]
        S6["6. Family History"]
        S7["7. Developmental"]
        S8["8. Physical Generals"]
        S9["9. Mental General"]
        S10["10. Vitals & Exam"]
        S11["11. Miasmatic Analysis"]
        S12["12. Case Totality"]
        S13["13. Diagnosis"]
        S14["14. Prescription"]
        S15["15. Investigations"]
        S16["16. Follow-Up"]
        S17["17. Outcome"]
        S18["18. Documentation"]
    end

    S1 --> S2 --> S3 --> S4 --> S5 --> S6
    S6 --> S7 --> S8 --> S9 --> S10 --> S11
    S11 --> S12 --> S13 --> S14 --> S15 --> S16 --> S17 --> S18
```

The read-only review surface, `clinical_case_sheet_screen.dart`, exposes a narrower set of 13 section filters plus **All**; it is a viewer over the same record, not a second model.

---

## 2. Structure of the 18 Clinical Sections

Each clinical dimension is represented by a dedicated, strongly-typed domain model in [`lib/features/clinical/models/case_record_models.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/clinical/models/case_record_models.dart). Every model is a plain immutable Dart class with `toJson()` / `fromJson()`, and the aggregate `MasterCaseRecordData` serialises each group into its own JSON envelope — so a section can gain fields without a table migration.

### 2.1 Section 1: Identification (`PatientIdentificationDetails`)
Captures administrative context: registration serial number (`regNo`), date of first visit, name, age, biological gender, date of birth, occupation, residential address, contact number, and marital status.

### 2.2 Section 2: Chief Complaints (`ChiefComplaintDetail`)
A repeatable list, structured according to the classical **LSRS Framework**:
- **Location & Extension**: Specific anatomical tissue affected and radiation vectors (`location`, `extensionRadiation`).
- **Sensation**: Qualitative nature of discomfort (e.g. *burning*, *stitching*, *throbbing*, *numbness*).
- **Modalities**: Factors that worsen or relieve the symptom:
  - Aggravations (`modalitiesAgg`): e.g. *worse 3 AM, cold air, movement*.
  - Ameliorations (`modalitiesAmel`): e.g. *better warm drinks, pressure, lying on affected side*.
- **Concomitants**: Symptoms that appear synchronously with the complaint without pathological relation (`concomitants`).
- **Causation & Dynamics**: Aetiological factors (`causation`), periodicity, onset time, and severity rating.

### 2.3 Section 3: Other Complaints (`additionalComplaints`)
A single free-text field on `MasterCaseRecordData` for secondary or incidental complaints that do not warrant a full LSRS entry. It is packed into the same JSON envelope as the HPI.

### 2.4 Section 4: History of Present Illness (`HpiDetails`)
Traces the chronological evolution of the present complaint: initial onset, progression timeline, preceding medical treatments, physiological responses to previous therapies, and precipitating environmental or emotional triggers.

### 2.5 Section 5: Past History (`PastHistoryDetails`)
Chronicles historical illnesses with special attention to **suppressed pathologies**:
- Childhood illnesses: eruptive fevers (measles, mumps, varicella).
- Chronic medical conditions and hospitalizations.
- Major surgeries and trauma (`PastDiseaseEntry`).
- Historical allopathic and prior homeopathic treatments (vital for identifying antidoted or drug-suppressed miasms).

### 2.6 Section 6: Family History (`FamilyHistoryDetails`)
Evaluates hereditary diathesis across three familial generations: paternal line, maternal line, and immediate family (siblings, spouse, children). Tracks familial incidence of diabetes, cancer, tuberculosis, autoimmune diseases, and psychiatric disorders.

### 2.7 Section 7: Developmental (`DevelopmentalHistoryDetails`)
Intrauterine, birth and developmental history — crucial for pediatric and constitutional cases:
- Maternal physical and emotional health during gestation.
- Gestational age, birth weight, and delivery complications (caesarean vs vaginal).
- Neonatal history, infant breastfeeding duration.
- Chronological milestones: dentition, walking, speech acquisition.

### 2.8 Section 8: Physical Generals (`PhysicalGenerals`)
Constitutional reactions of the organism as an integrated biological whole:
- **Thermals (`thermal`)**: Reaction to atmospheric temperatures (*Ambithermal*, *Chilly* [wants warmth], *Hot* [wants cold air/cooling]).
- **Alimentary**: Thirst frequency and volume, appetite, hunger dynamics during fasting, specific food cravings (salt, sweet, fats, sour, spicy), food aversions, and gastrointestinal intolerances.
- **Excretions & Discharges**: Stool character and difficulties, urinary symptoms, perspiration distribution and odor.
- **Sleep & Dreams**: Preferred sleeping position, onset latency, nocturnal disturbances, recurrent or vivid dreams.
- **Reproductive & Hormonal**: Menstrual rhythm, flow character, and obstetric history.

### 2.9 Section 9: Mental General (`MentalGenerals`)
The highest-ranked hierarchy in Kentian case analysis (§210–§230 of *Organon*):
- General disposition, irritability, temper, and grief reactions.
- Anxieties, dreads, and specific phobias (heights, dark, storms, illness, animals).
- Social orientation: desire for company versus desire for solitude.
- Consolation response: ameliorated by consolation vs aggravated/irritated by comforting.
- Intellect & Will: confidence, memory, concentration, reaction to reprimand, response to contradiction.

### 2.10 Section 10: Vitals & Exam (`ClinicalExamVitals`)
Integrates clinical observation with objective examination:
- General physical appearance, nutritional build, pallor, icterus, cyanosis, clubbing, lymphadenopathy, and peripheral edema.
- Objective vitals: blood pressure, pulse, respiratory rate, body temperature, $\text{SpO}_2$, height, weight, and derived BMI.
- Systemic physical examination: Cardiovascular (CVS), Respiratory, Abdomen, Central Nervous System (CNS), Musculoskeletal, and Dermatological.
- Dental chart integration (`dentalChartJson`) — a 32-tooth odontogram ships under `lib/features/clinical/`.

### 2.11 Section 11: Miasmatic Analysis (`MiasmaticAnalysis`)
Records the physician's own miasmatic triage according to Hahnemann's theory of chronic miasms. The fields are descriptive capture; no classifier or inference runs over them:
- **Psora**: Functional disturbances, hypersensitivity, deficiency, pruritus.
- **Sycosis**: Excessive tissue proliferation, overgrowth, retention, catarrh.
- **Syphilis**: Degeneration, tissue destruction, ulceration, structural loss.
- **Tubercular**: Rapid wasting, respiratory weakness, alternating symptom states.
- Dominant vs secondary mixed miasmatic dominance, as entered by the physician.

### 2.12 Section 12: Case Totality (`CaseTotality`)
The physician's written synthesis of the case. **Every field on this model is a free-text `String`** bound to a plain `TextEditingController`:
- `totalityOfSymptoms`, `characteristicSymptoms`, `generals`, `particulars`, `mentalGenerals`, `physicalGenerals`, `modalities`, `concomitants`, `causation`.
- `repertoryUsed`, `rubricsSelected`, `repertorialResult` — the physician types which repertory they consulted, which rubrics they took, and what came out. **These are notes, not a lookup.** No rubric database, no search index, no scoring.
- `materiaMedicaCorrelation`, `differentialRemedies`, `finalRemedySelection`, `potency` (defaults to `200CH`), `justification`.

Remedy name entry is assisted by `kCuratedRemedies` in [`lib/core/widgets/remedy_autocomplete_field.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/core/widgets/remedy_autocomplete_field.dart) — a hardcoded autocomplete list of roughly 50 Latin remedy names. There is no bundled materia medica and no remedy catalogue beyond that list.

### 2.13 Section 13: Diagnosis (`ClinicalAssessmentDetails`)
Formulates formal medical diagnoses: provisional diagnosis, differential diagnosis, confirmed working diagnosis, comorbidities, and red flag warnings requiring emergency referral.

### 2.14 Section 14: Prescription (`PrescriptionPlanDetails`)
Specifies the medicinal posology: remedy name, potency, dose quantity, repetition frequency, administration vehicle, dietary restrictions, and prescribing rationale.

### 2.15 Section 15: Investigations (`InvestigationsPlanDetails`)
Tracks pathology markers (blood chemistry, hormone panels, microbiology) and diagnostic imaging reports with attachment reference tracking.

### 2.16 Section 16: Follow-Up (`FollowUpDetails`)
Tracks patient response over elapsed visit intervals: interval since previous visit, overall response, chief-complaint changes, new or adverse symptoms, aggravation and improvement notes, and shifts in generals, mentals, sleep, appetite/thirst, stool/urine, perspiration and energy — plus the follow-up prescription, potency, dose repetition and next follow-up date.

### 2.17 Section 17: Outcome (`OutcomeDetails`)
Records longitudinal status (`finalStatus`, default *Under Active Treatment*), degree of improvement, treatment duration, reason for discontinuation, loss to follow-up, and closing notes.

### 2.18 Section 18: Documentation (`DocumentationDetails`)
Provenance of the record itself: data source, original paper-register reference, transcription notes, and information the transcriber could not read clearly. Relevant when historical case registers are being digitised.

> **Model without a section:** `LifestyleHistoryDetails` (diet, caffeine/tobacco/alcohol, activity, hygiene, stressors) is part of `MasterCaseRecordData` and is loaded and saved by the authoring screen, but its controllers are not rendered by any of the 18 section cards. Treat it as persisted-but-unexposed until a section is wired for it.

---

## 3. Not built — proposed design: Repertorization & Totality Synthesis

> **Status: NOT IMPLEMENTED.** None of this exists in the codebase. There is no repertory engine, no rubric database, no full-text index, no remedy grading data and no scoring code. It is kept here as a design sketch for future work, not as a description of the app. §2.12 describes what actually ships: free-text capture.

A future repertorial scoring engine could switch between classical repertory models:

```mermaid
flowchart TD
    Obs[18-Section Clinical Observation] --> Triage[Symptom Classification]

    Triage --> Kent[Kentian Hierarchy<br>Mental Generals > Physical Generals > Particulars]
    Triage --> Boenn[Boenninghausen Method<br>Complete Symptom: Location + Sensation + Modality + Concomitant]
    Triage --> Boger[Boger-Boenninghausen<br>Pathological Generals & Tissue Affinities]

    Kent --> Scoring[Weighted Totality Scoring Engine]
    Boenn --> Scoring
    Boger --> Scoring

    Scoring --> MiasmFilter[Miasmatic Filter Triage]
    MiasmFilter --> Simillimum[Ranked Simillimum Remedies]
```

### 3.1 Proposed scoring formulation (not implemented)
If rubrics were assembled from the patient's case, candidate remedies could be ranked using a multi-variable scoring equation:

$$\text{Score}(R) = w_c \cdot C(R) + \sum_{i=1}^{N} G(R, r_i) \cdot H(r_i)$$

Where:
- $C(R)$ is the total count of selected rubrics covered by remedy $R$.
- $G(R, r_i) \in \{1, 2, 3, 4\}$ represents the classical provings grade of remedy $R$ in rubric $r_i$.
- $H(r_i)$ is the hierarchical weight assigned to rubric category $r_i$:
  - $\text{Mental Generals}: H(r_i) = 1.5$
  - $\text{Physical Generals / Thermals}: H(r_i) = 1.3$
  - $\text{Particulars / Modalities}: H(r_i) = 1.0$
- $w_c$ is the coverage priority scalar ensuring comprehensive coverage outweighs isolated high-grade rubrics.

Prerequisites before any of this is buildable: a licensed or public-domain rubric dataset, a remedy-grading table, and a searchable index. None of the three exists in the repo today.

---

## 4. Potency Values in the Prescription UI

Potency is stored as a free-form `String` on `PrescriptionPlanDetails` and `CaseTotality`. The prescription dialog ([`add_edit_prescription_dialog.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/clinical/presentation/add_edit_prescription_dialog.dart)) offers a flat picker of 15 standard values and preserves any custom value already on the record:

`Q / MT`, `3X`, `6X`, `12X`, `30C`, `200CH`, `1M`, `10M`, `50M`, `CM`, `0/1 (LM1)`, `0/3 (LM3)`, `0/6 (LM6)`, `0/12 (LM12)`, `0/30 (LM30)`.

The app does not model dilution ratios, scale families or repetition rules — those stay with the prescriber. The table below is clinical reference material for readers of this document, not a description of app logic:

| Scale | Dilution Ratio | Potencies offered in the picker | Primary Indication & Repetition |
| :--- | :--- | :--- | :--- |
| **Centesimal (C / CH)** | $1:100$ | `30C`, `200CH`, `1M`, `10M`, `50M`, `CM` | Acute states (`30C`), initial constitutional taking (`200CH`), deep psychological cases (`1M+`). Single dose or infrequent repetition. |
| **Decimal (X / D / DH)** | $1:10$ | `3X`, `6X`, `12X` | Biochemic Cell Salts (Schüssler) and solid mineral triturations. Frequent daily repetition (TDS/QID). |
| **50-Millesimal (LM / Q)** | $1:50,000$ | `LM 0/1` … `LM 0/30` | Advanced chronic pathology, hypersensitive patients. Daily liquid succussed doses with minimal therapeutic aggravation. |

---

## 5. Follow-Up Capture & Hering's Law of Cure (clinical reference)

`FollowUpDetails` (§2.16) captures the raw observations a physician needs in order to judge direction of cure across visits. The interpretation stays with the physician: **the app contains no direction-of-cure logic, no Kent's-observations rules engine and no suggested action.** The material below documents the clinical reasoning those fields are designed to support.

```mermaid
graph TD
    FU[Follow-up Visit Encounter] --> Assessment[Evaluate Direction of Symptom Shifts]

    Assessment --> HL[Hering's Law Verification]
    HL --> D1["1. Above Downward?<br>(e.g. Facial eczema cleared, leg rash appeared)"]
    HL --> D2["2. Within Outward?<br>(e.g. Asthma relieved, skin eruption emerged)"]
    HL --> D3["3. More to Less Important Organ?<br>(e.g. Heart palpitations resolved, knee pain returned)"]
    HL --> D4["4. Reverse Order of Appearance?<br>(e.g. Most recent symptom cleared first)"]

    D1 & D2 & D3 & D4 --> Curative[True Curative Progression]
    Curative --> ActionPlacebo["Prescribe Placebo / Sac Lac<br>Do not disturb active curative action"]

    Assessment --> Opp[Opposite Progression: Suppression]
    Opp --> ActionReassess["Pathology Driven Deeper<br>Antidote or Retake Totality"]
```

### 5.1 Kent's Observations Matrix (physician reference, not app behaviour)

| Follow-Up Clinical Observation | Pathological Interpretation | Recommended Clinical Action |
| :--- | :--- | :--- |
| **Short, sharp aggravation followed by prolonged improvement** | Accurate simillimum prescribed; patient vitality is robust. | **Wait & Watch**: Dispense Placebo (*Sac Lac*). Do not repeat. |
| **Prolonged aggravation with slow, gradual recovery** | Remedy was accurate, but potency was excessively high or tissue pathology is deep. | **Observe closely**: Do not repeat; next time select LM or lower potency. |
| **Prolonged aggravation with progressive vital decline** | Remedy was an excessively deep anti-miasmatic given in advanced structural incurable disease. | **Antidote immediately**: Administer low-potency palliative or indicated antidote. |
| **Amelioration followed immediately by relapse** | Remedy was merely superficial or partial palliative; or strong maintaining cause exists. | **Re-case taking**: Find deeper constitutional Simillimum or eliminate obstacle to cure. |
| **Old symptoms reappear in reverse chronological order** | Healing is progressing strictly along **Hering's Law**. Ideal curative reaction. | **Placebo**: Never interfere with returning historical symptoms. |
| **Entirely new symptoms emerge after prescription** | Remedy was erroneous; proving of the unindicated remedy is occurring. | **Antidote or Re-prescribe**: Retake totality incorporating the new symptoms. |
