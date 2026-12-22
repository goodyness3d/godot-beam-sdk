"""Checks requests recorded by the tests against Beam's published OpenAPI schema.

    python tests/check_schema.py requests.jsonl player-json.json

Record requests by running the tests with BEAM_TEST_DUMP=<absolute path>.
The schema is at https://api.beta.onbeam.com/api/player-json
"""
import json
import re
import sys
from urllib.parse import parse_qs, urlsplit

TYPES = {"string": str, "boolean": bool, "array": list, "object": dict}


def check(value, schema, where, schemas):
    if "$ref" in schema:
        schema = schemas[schema["$ref"].split("/")[-1]]
    if value is None:
        return [] if schema.get("nullable") else [f"{where}: null"]
    kind = schema.get("type")
    if kind in ("integer", "number"):
        good = isinstance(value, (int, float)) and not isinstance(value, bool)
        if not good or (kind == "integer" and not isinstance(value, int)):
            return [f"{where}: {value!r} is not {kind}"]
    elif kind in TYPES and not isinstance(value, TYPES[kind]):
        return [f"{where}: {value!r} is not {kind}"]
    if "enum" in schema and value not in schema["enum"]:
        return [f"{where}: {value!r} not in {schema['enum']}"]
    problems = []
    if isinstance(value, list):
        for i, item in enumerate(value):
            problems += check(item, schema.get("items", {}), f"{where}[{i}]", schemas)
    if isinstance(value, dict) and "properties" in schema:
        for name in schema.get("required", []):
            if name not in value:
                problems.append(f"{where}: missing {name}")
        for name, item in value.items():
            if name not in schema["properties"]:
                problems.append(f"{where}: unknown field {name}")
            else:
                problems += check(item, schema["properties"][name], f"{where}.{name}", schemas)
    return problems


def main():
    with open(sys.argv[1], encoding="utf8") as f:
        requests = [json.loads(line) for line in f if line.strip()]
    with open(sys.argv[2], encoding="utf8") as f:
        api = json.load(f)
    schemas = api["components"]["schemas"]
    problems, used = set(), set()
    for request in requests:
        url = urlsplit(request["url"])
        for template, methods in api["paths"].items():
            pattern = re.sub(r"\{[^}]+\}", "[^/]+", template)
            operation = methods.get(request["method"].lower())
            if operation and re.fullmatch(pattern, url.path):
                break
        else:
            problems.add(f"{request['method']} {url.path}: not in the schema")
            continue
        name = f"{request['method']} {template}"
        used.add(name)
        allowed = {p["name"] for p in operation.get("parameters", []) if p["in"] == "query"}
        for key in parse_qs(url.query):
            if key not in allowed:
                problems.add(f"{name}: unknown query parameter {key}")
        content = operation.get("requestBody", {}).get("content", {}).get("application/json")
        if content:
            body = json.loads(request["body"] or "{}")
            problems.update(f"{name} {p}" for p in check(body, content["schema"], "body", schemas))
        elif request["body"]:
            problems.add(f"{name}: unexpected body")
    print(f"{len(requests)} requests, {len(used)} endpoints:")
    print("\n".join(f"  {name}" for name in sorted(used)))
    print("\n".join(sorted(problems)) or "All match the schema.")
    sys.exit(1 if problems or not requests else 0)


main()
