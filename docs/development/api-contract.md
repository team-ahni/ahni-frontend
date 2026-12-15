# Backend API contract

The backend-generated OpenAPI document is AHNI Mobile's only API contract. The app must not connect to Supabase PostgreSQL directly.

## Current snapshot

- Backend source: `feat/academic-registration-and-multi-major` working tree based on `a06c758`, adding multi-major admission metadata and scoped assessment.
- OpenAPI title: `AHNI API`
- OpenAPI version: `v1`
- Source SHA-256: `7bae8546fff16effef4a3f66e2a70d30da8130f6ee7c36cd42e9452e4fd94df1`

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

OCR 과목 후보·정확 일치·오타 보정·수동 선택은 모두 `GET /api/v1/lectures/courses?academicYear=&term=`의 학기별 개설 목록을 사용합니다. 학기마다 한 번 조회하며 다른 학기나 활성 전체 카탈로그로 대체하지 않습니다. 과거 개설 자료가 비어 있으면 등록 전에 안내하고 제출을 막습니다. 서버는 저장 시 다시 개설 여부를 검증하므로 조회 후 개설 삭제도 우회할 수 없습니다.

Notice `bodyJson` is a nullable Tiptap document. Legacy notices use `body`. Photos are fetched through authenticated `/api/v1/notices/{noticeId}/images/{imageId}` (student) or `/api/v1/admin/notices/{noticeId}/images/{imageId}` (administrator), never public storage URLs. The admin saves new photos with the document in one multipart request. Deploy V34 and configure the private `notice-images` bucket before using rich notice writes.

Graduation policies add optional minFoundationCredit and evaluationComplete response fields. New writes may send a separate foundation minimum; old updates that omit it preserve the current minimum. Graduation progress adds credits.foundation and evaluationComplete. If evaluationComplete is false, requirementsMet must be false and the client must show the incomplete-evaluation notice. Deploy V35 and the matching backend before relying on imported primary policies.

Graduation progress adds optional nullable `coreGeneral` with independent designated-course and GED-area routes. Either complete route satisfies core education; partial routes are never combined. The mobile app displays route counts, areas and credits. Legacy responses without this field remain supported; administrator forms are unchanged. All imported policies still have evaluationComplete=false until English and substitution/waiver rules are implemented. No database migration is needed.

Graduation progress adds nullable policyEvaluation (`primary-2026-12-01`) and required-course waived/matchedCourseCode. Its reviewed policy assessment can confirm a fully satisfied student even when the requirement snapshot retains its historical evaluationComplete=false. The mobile client recognizes the supported version and uses progress.evaluationComplete for that assessment; legacy responses retain the old joint guard. Personal-history exemptions are never guessed. Mechatronics 2024 uses user-approved 40 general credits. The backend must deploy first. No database or Flyway changes.

`GET /api/v1/graduation-multi-progress` returns scoped partial results for each active major. The new app uses it for multi-major students and keeps the previous single-primary path otherwise; a 404 for the new path supports older servers. Unknown policies, missing acceptance dates, unresolved foundation allocation and actual overlapping course use remain explicit review states. Student profile/update contracts add separate optional acceptance year/regular term and explicit clear flags. V36 was applied to the local development DB and operating Supabase with user approval on 2026-12-03; operating Flyway validation passed, and existing data was preserved. Deploy the matching backend and app to enable the feature. No policy rows are seeded.
