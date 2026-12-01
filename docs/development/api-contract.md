# Backend API contract

The backend-generated OpenAPI document is AHNI Mobile's only API contract. The app must not connect to Supabase PostgreSQL directly.

## Current snapshot

- Backend source: `feat/graduation-policy-evaluation` at `b49830f6f2dc953976441665bdc1a51d26dd9f6a` with reviewed English, general-category and substitution evaluation.
- OpenAPI title: `AHNI API`
- OpenAPI version: `v1`
- Source SHA-256: `d0afe28aaf6507d5ce9b0ba523c600f97f7f411f69f8c6d93b421b7b57614ce7`

This snapshot adds `POST /api/v1/students/me/relink-requests` (`202`) for a recreated account whose registration returned `409 STUDENT_EMAIL_ALREADY_REGISTERED`.

This snapshot includes authenticated lecture lookup and student timetable CRUD.
The app sends only lecture UUIDs; the backend checks ownership and time conflicts.
Lecture responses now expose `professorName` directly, preserving joint-instructor
text. The old nested `professor` object and professor CRUD are removed. Deploy
this client with the backend V26 migration and updated administrator client.
The snapshot also includes the administrator-only atomic lecture import API.
Scholarship eligibility and administrator scholarship criteria endpoints are preserved.
Administrator lecture updates preserve lecture and timetable entry identities;
their details appear on the next mobile refresh. Deleting an offering removes
its student timetable entries but preserves catalog courses and grades. The
new administrator routes do not change the mobile request/response formats.

`GET /api/v1/course-recommendations?academicYear=&term=` returns read-only, rule-based course recommendations for a regular term (`FIRST`/`SECOND`; seasonal terms return `400 INVALID_REQUEST`). The timetable tab opens it for the selected semester. Reasons are `GRADUATION_REQUIRED`, `OVERDUE`, `RECOMMENDED_NOW`, and `RETAKE`; unknown values are rejected at the boundary. Deploy the backend before enabling this client.

Inquiry attachment uploads must set the multipart part `Content-Type` (`image/jpeg`, `image/png`, or `application/pdf`); the backend rejects `application/octet-stream` with `UNSUPPORTED_INQUIRY_ATTACHMENT_TYPE`.

The profile support section opens the published notice list with authenticated
`GET /api/v1/notices`. The list displays the title, body preview, and publication
date in server order. The detail screen uses the full text from the same response. Deploy the notice API before releasing this client.

## Update procedure

From the mobile repository root, run:

```bash
./scripts/update-api-contract /absolute/path/to/ahni-backend/docs/api/openapi.json
```

The script copies the exact generated JSON and immediately runs the contract test. Do not edit `contracts/backend-openapi.json` manually. Every update must record the source backend commit and SHA-256 in this guide.

A backend API change is ready for mobile consumption only after the backend implementation, tests, authentication and authorization requirements, stable error examples, and generated OpenAPI document are updated together.

OCR 과목 조회는 `GET /api/v1/courses`의 활성 카탈로그를 한 번 받아 학수번호로 대조합니다. 과목 표시·확인을 위한 조회 기준이며 등록 가능 여부를 보장하지 않습니다. `POST /api/v1/grades` 및 연도·학기를 바꾸는 수정은 백엔드 `962d105`의 기존 정책대로 해당 학기 `lecture` 개설 여부를 검증합니다. 해당 학기의 개설 강의가 없는 과거 성적 등록은 현재 거절됩니다. 학생 소유권, 중복, 학점·등급 및 재수강 검증을 유지합니다. 수동 과목 검색도 기존 `/api/v1/lectures/courses`를 계속 사용합니다. 조회와 등록 기준 통합은 후속 작업입니다.

Notice `bodyJson` is a nullable Tiptap document. Legacy notices use `body`. Photos are fetched through authenticated `/api/v1/notices/{noticeId}/images/{imageId}` (student) or `/api/v1/admin/notices/{noticeId}/images/{imageId}` (administrator), never public storage URLs. The admin saves new photos with the document in one multipart request. Deploy V34 and configure the private `notice-images` bucket before using rich notice writes.

Graduation policies add optional minFoundationCredit and evaluationComplete response fields. New writes may send a separate foundation minimum; old updates that omit it preserve the current minimum. Graduation progress adds credits.foundation and evaluationComplete. If evaluationComplete is false, requirementsMet must be false and the client must show the incomplete-evaluation notice. Deploy V35 and the matching backend before relying on imported primary policies.

Graduation progress adds optional nullable `coreGeneral` with independent designated-course and GED-area routes. Either complete route satisfies core education; partial routes are never combined. The mobile app displays route counts, areas and credits. Legacy responses without this field remain supported; administrator forms are unchanged. All imported policies still have evaluationComplete=false until English and substitution/waiver rules are implemented. No database migration is needed.

Graduation progress adds nullable policyEvaluation (`primary-2026-12-01`) and required-course waived/matchedCourseCode. Its reviewed policy assessment can confirm a fully satisfied student even when the requirement snapshot retains its historical evaluationComplete=false. The mobile client recognizes the supported version and uses progress.evaluationComplete for that assessment; legacy responses retain the old joint guard. Personal-history exemptions are never guessed. Mechatronics 2024 uses user-approved 40 general credits. The backend must deploy first. No database or Flyway changes.
