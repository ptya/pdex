<!-- placeholders: {{BACKEND_PKG_DIR}} — the Django package root that holds the apps (e.g. apps/backend/backend);
     {{BACKEND_TEST_CMD}} — the command that runs the backend test suite;
     {{BACKEND_LINT_CMD}} — the ruff invocation that lints and format-checks the backend.
     The rules below hold for any Django/DRF project on these conventions; only these values are
     project-specific.
     label: Django -->
---
paths:
  - '{{BACKEND_PKG_DIR}}/**/*.py'
---

# Django / DRF Rules

Business logic lives in the service layer; Django — view, serializer, signal, admin, task — is
wiring. The view coordinates, the service works.

The numbers in each heading cite the project's own numbered Django convention pages (`01`–`10` for
the API rules, `svc 01`–`svc 06` for the service rules). **Where those pages and this file
disagree, the pages win.**

## Base View and Permissions (01)

- Every concrete view descends from the project's `BaseAPIView`, which converts camelCase both ways.
- **Hierarchical**: a `[Domain]APIView(BaseAPIView)` defines the permissions a domain shares;
  endpoint views descend from it and inherit them.
- **`permission_classes` is AND.** Every element of the tuple must pass, evaluated in order — the
  first `False` is a 403.
- **An override is total, not an extension.** A view needing different permissions replaces the
  whole tuple.

## RESTful URL and View Structure (02)

- **Root view** (`/[domain]/`) handles `get` (list) and optionally `post` (create); **record view**
  (`/[domain]/<id>/`) handles `get`/`patch`/`delete`. The HTTP method identifies the operation —
  never a separate URL for it.
- Method-specific permissions use the `@drf_permission_classes([...])` decorator, **not** a
  `get_permission_classes()` override.
- **Don't restructure an existing non-RESTful endpoint** just to comply, and public APIs least of
  all. This is the default for new endpoints and internal APIs.

## View Structure and OpenAPI (03)

- **Nested serializers**: the request and response serializers live inside the view class, not at
  module level, named `{Function}Request` and `{Function}Response`.
- A serializer several views share may move to `serializers.py` — the view still declares it, by
  subclassing.
- **`@extend_schema` is mandatory on every endpoint**, with all five fields: `tags` (the logical
  group), `description` (short), `operation_id` (a unique PascalCase identifier), `request` (a
  serializer class or `None`), and `responses` (every possible HTTP status documented).
- **URL parameters are type-annotated in the method signature**:
  `def patch(self, request: Request, company_id: int, item_id: int) -> Response:`.
- **Query vs body**: GET takes `parameters=[FilterSerializer]` and reads `request.query_params`;
  POST takes `request=BodySerializer` and reads `request.data`.

## Request Handling — Three Steps, In Order (04)

```python
def patch(self, request: Request, company_id: int, item_id: int) -> Response:
    # 1. Validate (raise_exception=True gives an automatic 400)
    req = self.UpdateRequest(data=request.data)
    req.is_valid(raise_exception=True)

    # 2. Service call — business logic, no direct ORM
    result = ItemService().update(request.company_user, item_id, req.validated_data)

    # 3. Response (context={"request": request} so the serializer can build URLs)
    return Response(self.UpdateResponse(result, context={"request": request}).data)
```

## No Direct ORM in a View (05)

No `Model.objects.get(...)`, no `.save()`, no `.delete()` in a view. Business logic goes into a
service method.

## Never `ModelSerializer` (06)

Always an explicit `serializers.Serializer`. The API contract stays separate from the model: a model
change can't break the API, no field leaks by accident, validation stays under your control, and
versioning is simpler.

## Validation Rules (07)

Field level:

- `allow_blank=True` when an empty string is valid
- `allow_null=True` when `None` is valid
- `max_length` whenever the column has a limit
- `ListField` always carries `child=...`
- `required=False` on optional fields

**A nested structure is a nested class, never `inline_serializer`:**

```python
class UpdateRequest(serializers.Serializer):
    class UpdateRequestParams(serializers.Serializer):
        key = serializers.CharField()
        value = serializers.CharField()

    params = UpdateRequestParams(many=True)
```

`inline_serializer` is a drf-spectacular documentation tool — fine in `@extend_schema`'s
`responses=`, wrong for a code-level serializer definition: it supports no `SerializerMethodField`,
and two parallel mechanisms confuse the reader.

## Pagination (08)

Cursor-based, through two shared components:

- `paginated_serializer(ResponseSerializer)` in the schema's `responses={200: ...}`.
- `get_paginated_response(...)` in the view's return — **every argument keyword-only**:
  `serializer_class`, `queryset`, `request`, `view`.
- The service **returns a QuerySet, never a list**, so the paginator can cursor over it.
  `select_related`/`prefetch_related` belong in the service.

Response shape:

```json
{ "results": [], "next": "...?cursor=...", "previous": "...?cursor=..." }
```

## Checklist for a New Endpoint (10)

- [ ] Nested serializer classes (`{Function}Request`, `{Function}Response`)
- [ ] Correct base class inherited (`[Domain]APIView`)
- [ ] Permissions right — inherited, or the whole tuple overridden
- [ ] `@extend_schema` with every mandatory field (`tags`, `description`, `operation_id`,
      `request`, `responses`)
- [ ] Type annotations in the method signature
- [ ] Request validated with `raise_exception=True`
- [ ] Service call — no direct ORM in the view
- [ ] `ListField` given a `child=`
- [ ] `allow_blank`, `allow_null`, `max_length` set as the data requires
- [ ] A response serializer structures the response
- [ ] A list endpoint uses `get_paginated_response` plus a queryset-returning service

## Service Ownership (svc 01)

- **Exactly one owning service per model.** Every read and write goes through it; it knows the
  model's invariants. One service may own several models that move together, where the dependent has
  no independent lifecycle.
- **To reach another service's model, inject that service and call it** — don't import the model and
  don't query it. Reading a foreign model through a join (`Foo.objects.filter(bar__name=...)`) is
  fine; the boundary is strict on **writes**: creating, mutating or deleting another owner's model
  is out.
- **An internal view and the public API go through the same service method.** A method that exists
  only for the public API says so in its name (`list_for_public_api`, `delete_tags`).
- **When a service outgrows itself, compose — no facade, no repository.** The owner keeps the model
  and stays its only write surface; the new use case gets its own service that injects and calls the
  owner. Two invariants: only the owner writes to the model, and the dependency runs use case →
  owner, never back (don't hide a cycle behind a local import). The owner is a noun, the use case a
  capability (avoid `UseCase*`). The owner offers **bulk** methods against N+1; a cross-model
  transaction lives in the use-case service; a read may bypass through a query service, a write
  never.

### File layout

- A `services/` package in the app, one service class per file with a `_service.py` suffix:
  `{{BACKEND_PKG_DIR}}/<app>/services/foo_service.py` holds `class FooService`.
- `services/__init__.py` stays empty — no re-exports. Callers import the real module:
  `from <root package>.<app>.services.foo_service import FooService`.
- A legacy `services.py` / `_services.py` may exist; don't put new code in it.

## Class Shape and DI (svc 02)

- **Every service is instance-based.** Callers always write `FooService().method(...)`, even when
  there is no dependency yet (then there's no explicit `__init__`), so adding one later doesn't
  break the call sites.
- **Instance methods only** — never `@classmethod` or `@staticmethod`, for that same reason.
- **Inject what a test replaces** (external services, I/O boundaries): one injectable parameter per
  dependency, defaulted to `None`, typed `XService | None`, stored on `self._<name>`, instantiated
  by `use_or_create(passed, XService)`. A dependency that is never faked may be constructed directly
  in `__init__`; anything you swap for a double has to be injectable.

```python
class FooService:
    def __init__(self, remote_service: RemoteService | None = None) -> None:
        self._permission_service = PermissionService()
        self._remote_service = use_or_create(remote_service, RemoteService)
```

- **Cross-service calls**: injection plus an instance method. On a circular import, a local
  `from ... import ...` inside the method or `__init__` is accepted — don't reshape the model graph
  for it.
- **Type every signature**, parameters and return, with literal builtins (`list`, `dict`,
  `X | None`, not `List`/`Optional`). Return a concrete type (`QuerySet[Model]`, `Model | None`,
  `set[int]`); avoid `Any`.
- **Naming**: `get_by_<field>` a single-row lookup, `list_<scope>` a queryset read,
  `create`/`update`/`delete` a mutation, `_filter_for_<x>`/`_annotate_<x>` a private query builder.
- **Name the shape when a signature or a return grows** — typically `create`, `update`, a filtered
  list: a `TypedDict`, a `@dataclass`, or Pydantic, rather than a long keyword list or an ad-hoc
  `dict`. There is no settled preference among the three — argue the choice, and ask when unsure.
  Definitely out: 6+ parameters on one method, and a `dict[str, Any]` return with known fixed keys.

## Data Access (svc 03)

**Single-row read.** Returns `Model | None` by default, with raising opt-in through a flag or a
sibling method. What it raises is a **domain exception defined in the service module**, so callers
don't depend on Django's `DoesNotExist`.

**List read.** Return a `QuerySet`, not a list. Compose it from small private filter helpers, each a
no-op when its argument is `None`. **The first filter always narrows to the tenant key** —
`company_id`, or whatever this project's tenant column is.

**Writes.**

- `create`: derive and validate inside the method, not in the view; return the created instance.
  Where the caller can retry (a webhook, an integration, a Celery retry) make it idempotent — a
  unique constraint on the natural key plus `get_or_create`/`update_or_create`. The constraint is
  the protection; without it `get_or_create` races too.
- `update`: always give `.save()` an `update_fields=[...]`. An `auto_now` field (`updated_at`)
  refreshes only if it's in that list — include it explicitly when it should. Bulk:
  `.filter(...).update(...)`, but only where per-row signals aren't needed.
- A field a DB trigger computes is set by mutating the source rows, never by writing the computed
  field directly.

**Transactions.** `@transaction.atomic()` on any method performing more than one related write.
Enqueue after commit with `transaction.on_commit(lambda: task.delay(...))`. Never hold an atomic
block across a loop of external work (HTTP, object storage).

**Concurrency — unlocked by default.** Avoid row locking (`select_for_update`): with
`ATOMIC_REQUESTS` typically on, the lock holds until the end of the request (atomicity is not
isolation). The real hazard is the **naive read-modify-write**. A counter or running total → an
`F()` expression. A status transition → a conditional `update()` plus its rowcount
(compare-and-set). Create-if-absent or dedup → a unique constraint plus `get_or_create`. `F()` and
`update()` aren't free under `ATOMIC_REQUESTS` either — the UPDATE's row lock also holds until
commit, a shorter window than `select_for_update`, so keep the transaction short — and neither
refreshes `auto_now`. Lock only as a last resort, in a narrow scope, with `skip_locked`/`nowait`. An
`IntegrityError` caught by hand inside an atomic block needs a nested `atomic()`
(`get_or_create` does that itself), or the transaction is poisoned.

**Errors.** Service-specific exceptions in the same module. Raise a DRF `ValidationError` only where
the service genuinely is the natural input-validation point; otherwise a domain exception the view
translates. Use `raise ... from e` when wrapping an ORM exception.

## Logging (svc 04)

- `structlog`, with `logger = structlog.get_logger()` at the top of the module.
- **Structured kwargs, never an f-string**:
  `logger.warning("Cannot parse identifier", identifier=value, exc_info=True)`. The message is a
  short fixed sentence; the data is named kwargs, so it stays filterable in the log store. Field
  names are snake_case and stable (`company_id`, `user_id`); log an ID, never a whole model.
- **Levels**: `debug` developer observation, `info` a successful auditable business operation,
  `warning` unexpected but handled, `error` unrecoverable while the process continues, `critical`
  system-wide.
- **Where**: at side-effect boundaries — after a mutation, before and after an external call, on
  background-job dispatch, at entry points (public API, start and end of a Celery task).
  **Reads and deriving code stay silent.**
- `exc_info=True` on an exception, or `logger.exception(...)` in an `except` branch. Several log
  lines sharing one context → `log = logger.bind(...)` in local scope, traceable from the code;
  never global contextvars.
- If an upper layer (middleware, a Celery wrapper) already logs exceptions structurally, don't
  duplicate that in the service — this is project-dependent, so confirm it. Do log when you have
  extra service context, or when the exception won't reach the wrapper.
- **Never**: a secret (password, token, a full credential), PII on its own (email, phone, name — for
  auditing use the project's event-log service), a per-row log on a hot path, a log in a read-only
  lookup.

## Model Imports — Where They're Allowed (svc 05)

Import a model **directly** in exactly these places:

1. Django admin (`admin.py`).
2. The service that owns the model.
3. A type annotation, parameter or return — it couples, so be careful, and never let it become an
   excuse to smuggle ORM calls in.
4. Test code and factories (test infrastructure, not business logic).
5. Migrations.

Anywhere else — a view, a signal, a task, a management command, another service wanting to query —
is wrong, and the fix is a call through the owning service, not a new import site. An expensive or
circular type import goes under `if TYPE_CHECKING:` with a string annotation. Don't introduce an
intermediate `types.py`/DTO layer just to make an import disappear.

**Import style follows the app boundary**: relative inside an app
(`from .foo_service import ...`, `from ..models import Foo`), absolute across apps
(`from <root package>.tags.services.tag_service import TagService`) — which makes a boundary
crossing visible. A relative reference to **another** app (`..`) is forbidden; when you see one,
convert it to absolute.

## Tests (svc 06)

- **Test through public methods**, never private helpers, and assert *behavior* rather than internal
  mechanics. A bug fix always gets a regression test that fails without the fix.
- **Module-level functions**, not classes. **AAA** without explicit comments — blank lines separate
  the sections. Descriptive name: `test_<what>_<when>`. For DB access, `pytestmark =
  pytest.mark.django_db` at module level.
- **Tests sit beside the code they cover**, mirroring its layout: `<app>/tests/`, with endpoint tests
  under `<app>/tests/views/`. **Every `tests/` directory is a real package** — an empty
  `__init__.py`. Filename `test_<module-filename>.py`. **Look for an existing test file** for that
  service before adding a new one.
- **Fixtures, not a direct `Factory` import** (if a `user_factory` fixture exists, use it). Common
  setup goes into a fixture.
- **A service double is injected through the typed `__init__` parameter** —
  `FooService(bar_service=fake_bar)`. Not a global monkeypatch, not a class-level mock.
- **`on_commit`**: a callback enqueued with `transaction.on_commit(...)` doesn't run inside the test
  transaction by default — use `django_capture_on_commit_callbacks(execute=True)` (or
  `django_db(transaction=True)`), or the test passes silently while asserting nothing.
- **Query count**: a bulk operation gets a parametrized `django_assert_max_num_queries` at two input
  sizes (typically 1 and 3). Both passing at the same limit is what shows the query count is
  input-independent — no N+1.
- **Status codes** come `from rest_framework import status`, never hardcoded; give any other magic
  number a name. Every test is self-contained and order-independent.

## Migrations

Migration modules are generated. Change the model and regenerate — never hand-write or hand-edit a
migration to change behavior, and never edit one that has already been applied elsewhere. Only
`reviewer-database` reviews a migration, for data loss and existing data. A model import inside one
is an allowed import site (svc 05).

## Verification

Run `{{BACKEND_TEST_CMD}}` for the suite and `{{BACKEND_LINT_CMD}}` for lint and formatting. A
change isn't done until both pass — a green reading of the diff isn't a pass.

<!-- pdex:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the pdex plugin: changes here are reviewed by `reviewer-django`
(view/serializer/URL conventions, service-layer boundaries, DI and typing, data-access and
transaction rules, test conventions). Model and migration changes are also reviewed by
`reviewer-database`. Without the plugin, skip this section.
