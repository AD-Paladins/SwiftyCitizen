#!/usr/bin/env python3
"""Refresh data/official-answers.json from public sources.

Schema v1 (see odd/tasks/dynamic-official-answers.md, S5):
  {
    "schemaVersion": 1,
    "lastUpdated": "<ISO8601>",
    "national": {"president", "vicePresident", "speakerOfTheHouse",
                 "chiefJustice", "presidentParty", "verifiedAt"},
    "jurisdictions": {"<CODE>": {"stateName", "capital", "governor",
                                 "senators": [...], "houseDelegate",
                                 "verifiedAt"}, ...},
    "sources": {"<family>": "<url>", ...}
  }

Sources (stdlib only, no third-party dependencies):
  * Senators / nonvoting delegates: unitedstates/congress-legislators
    `legislators-current.yaml` (the old congress-members-current.csv is no
    longer published; the YAML is the canonical source and the CSV was a
    generated export of it).
  * Governors: Wikipedia "List of current United States governors" via the
    MediaWiki action API (the article cites the NGA Governors Roster).
  * National officials: https://www.uscis.gov/citizenship/testupdates

Behavior:
  * Any fetch or parse failure exits non-zero and leaves the file untouched.
  * The generated document is validated before it is written.
  * Idempotent: a block's `verifiedAt` is only refreshed when that block's
    data actually changed compared with the existing file; if nothing
    changed the file is not rewritten at all.
  * The write is atomic (temp file + os.replace in the same directory).
"""

from __future__ import annotations

import datetime as dt
import json
import os
import re
import sys
import tempfile
import urllib.request

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_PATH = os.path.join(REPO_ROOT, "data", "official-answers.json")

SOURCES = {
    "congressMembers": "https://raw.githubusercontent.com/unitedstates/congress-legislators/main/legislators-current.yaml",
    "governors": "https://en.wikipedia.org/wiki/List_of_current_United_States_governors",
    "governorsApi": "https://en.wikipedia.org/w/api.php?action=parse&page=List%20of%20current%20United%20States%20governors&format=json&prop=wikitext&redirects=1",
    "national": "https://www.uscis.gov/citizenship/testupdates",
    "capitals": "static (repo-maintained; verified 2024 against state government sites)",
}

USER_AGENT = "SwiftyCitizen-official-answers-updater/1.0"

STATE_CODES = {
    "Alabama": "AL", "Alaska": "AK", "Arizona": "AZ", "Arkansas": "AR",
    "California": "CA", "Colorado": "CO", "Connecticut": "CT", "Delaware": "DE",
    "Florida": "FL", "Georgia": "GA", "Hawaii": "HI", "Idaho": "ID",
    "Illinois": "IL", "Indiana": "IN", "Iowa": "IA", "Kansas": "KS",
    "Kentucky": "KY", "Louisiana": "LA", "Maine": "ME", "Maryland": "MD",
    "Massachusetts": "MA", "Michigan": "MI", "Minnesota": "MN",
    "Mississippi": "MS", "Missouri": "MO", "Montana": "MT", "Nebraska": "NE",
    "Nevada": "NV", "New Hampshire": "NH", "New Jersey": "NJ",
    "New Mexico": "NM", "New York": "NY", "North Carolina": "NC",
    "North Dakota": "ND", "Ohio": "OH", "Oklahoma": "OK", "Oregon": "OR",
    "Pennsylvania": "PA", "Rhode Island": "RI", "South Carolina": "SC",
    "South Dakota": "SD", "Tennessee": "TN", "Texas": "TX", "Utah": "UT",
    "Vermont": "VT", "Virginia": "VA", "Washington": "WA",
    "West Virginia": "WV", "Wisconsin": "WI", "Wyoming": "WY",
    "District of Columbia": "DC",
}

TERRITORY_CODES = {
    "American Samoa": "AS",
    "Guam": "GU",
    "Northern Mariana Islands": "MP",
    "Puerto Rico": "PR",
    "U.S. Virgin Islands": "VI",
}

CAPITALS = {
    "AL": "Montgomery", "AK": "Juneau", "AZ": "Phoenix", "AR": "Little Rock",
    "CA": "Sacramento", "CO": "Denver", "CT": "Hartford", "DE": "Dover",
    "FL": "Tallahassee", "GA": "Atlanta", "HI": "Honolulu", "ID": "Boise",
    "IL": "Springfield", "IN": "Indianapolis", "IA": "Des Moines",
    "KS": "Topeka", "KY": "Frankfort", "LA": "Baton Rouge", "ME": "Augusta",
    "MD": "Annapolis", "MA": "Boston", "MI": "Lansing", "MN": "Saint Paul",
    "MS": "Jackson", "MO": "Jefferson City", "MT": "Helena",
    "NE": "Lincoln", "NV": "Carson City", "NH": "Concord", "NJ": "Trenton",
    "NM": "Santa Fe", "NY": "Albany", "NC": "Raleigh", "ND": "Bismarck",
    "OH": "Columbus", "OK": "Oklahoma City", "OR": "Salem",
    "PA": "Harrisburg", "RI": "Providence", "SC": "Columbia",
    "SD": "Pierre", "TN": "Nashville", "TX": "Austin", "UT": "Salt Lake City",
    "VT": "Montpelier", "VA": "Richmond", "WA": "Olympia",
    "WV": "Charleston", "WI": "Madison", "WY": "Cheyenne",
    "DC": "Washington", "PR": "San Juan", "GU": "Hagåtña",
    "AS": "Pago Pago", "VI": "Charlotte Amalie", "MP": "Capitol Hill",
}

STATE_NAMES = {
    "AL": "Alabama", "AK": "Alaska", "AZ": "Arizona", "AR": "Arkansas",
    "CA": "California", "CO": "Colorado", "CT": "Connecticut",
    "DE": "Delaware", "FL": "Florida", "GA": "Georgia", "HI": "Hawaii",
    "ID": "Idaho", "IL": "Illinois", "IN": "Indiana", "IA": "Iowa",
    "KS": "Kansas", "KY": "Kentucky", "LA": "Louisiana", "ME": "Maine",
    "MD": "Maryland", "MA": "Massachusetts", "MI": "Michigan",
    "MN": "Minnesota", "MS": "Mississippi", "MO": "Missouri", "MT": "Montana",
    "NE": "Nebraska", "NV": "Nevada", "NH": "New Hampshire",
    "NJ": "New Jersey", "NM": "New Mexico", "NY": "New York",
    "NC": "North Carolina", "ND": "North Dakota", "OH": "Ohio",
    "OK": "Oklahoma", "OR": "Oregon", "PA": "Pennsylvania",
    "RI": "Rhode Island", "SC": "South Carolina", "SD": "South Dakota",
    "TN": "Tennessee", "TX": "Texas", "UT": "Utah", "VT": "Vermont",
    "VA": "Virginia", "WA": "Washington", "WV": "West Virginia",
    "WI": "Wisconsin", "WY": "Wyoming", "DC": "District of Columbia",
    "PR": "Puerto Rico", "GU": "Guam", "AS": "American Samoa",
    "VI": "U.S. Virgin Islands", "MP": "Northern Mariana Islands",
}

ALL_CODES = sorted(list(STATE_CODES.values()) + list(TERRITORY_CODES.values()))
assert len(ALL_CODES) == 56, f"expected 56 jurisdictions, got {len(ALL_CODES)}"

# Codes whose House representation is a nonvoting Resident Commissioner /
# Delegate (per the official USCIS rules). AS has none; DC and the
# states have no "houseDelegate" in this schema. (JD-A-003: MP does elect
# a nonvoting Delegate and must be included.)
NONVOTING_DELEGATE_CODES = {"PR", "GU", "VI", "MP"}


# --------------------------------------------------------------------------
# Fetch helpers
# --------------------------------------------------------------------------

def fetch(url: str) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            if resp.status != 200:
                raise RuntimeError(f"HTTP {resp.status} for {url}")
            return resp.read().decode("utf-8", errors="replace")
    except Exception as exc:  # noqa: BLE001 - reported and exits non-zero
        raise RuntimeError(f"failed to fetch {url}: {exc}") from exc


def _strip_quotes(value: str) -> str:
    value = value.strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in ("'", '"'):
        value = value[1:-1]
    return value.strip()


# --------------------------------------------------------------------------
# Congress: senators + nonvoting delegates
# --------------------------------------------------------------------------

def parse_legislators(text: str) -> tuple[dict[str, list[str]], dict[str, str]]:
    """Line-based parser for legislators-current.yaml (machine-generated,
    regular layout). Returns (senators by state code, delegates by code)."""
    senators: dict[str, list[str]] = {}
    delegates: dict[str, str] = {}
    # JD-A-005: delegate seats are chosen by latest term across members, so a
    # turnover cannot write the outgoing delegate's name in YAML file order.
    delegate_candidates: dict[str, list[tuple[str, dict]]] = {}
    member_name: str | None = None
    terms: list[dict] = []
    in_terms = False
    cur_term: dict | None = None

    def flush(member: str | None, member_terms: list[dict]) -> None:
        if not member or not member_terms:
            return
        # Current term = latest start date. (Past datasets omitted `end` on
        # the current term; this one carries projected end dates, so `end`
        # presence cannot be used as the currency signal.)
        term = max(member_terms,
                   key=lambda t: (t.get("start", ""), t.get("end") or ""))
        state = term.get("state")
        if term["type"] == "sen" and state in STATE_CODES.values():
            senators.setdefault(state, []).append(member)
        elif term["type"] == "rep" and state in NONVOTING_DELEGATE_CODES:
            delegate_candidates.setdefault(state, []).append((member, term))

    for line in text.splitlines():
        if line.startswith("- id:"):
            flush(member_name, terms)
            member_name, terms, in_terms, cur_term = None, [], False, None
            continue
        m = re.match(r"^    official_full:\s*(.+)$", line)
        if m:
            member_name = _strip_quotes(m.group(1))
            continue
        if line.startswith("  terms:"):
            in_terms = True
            continue
        if not in_terms:
            continue
        m = re.match(r"^  - type: (sen|rep)\s*$", line)
        if m:
            cur_term = {"type": m.group(1)}
            terms.append(cur_term)
            continue
        m = re.match(r"^    (state|party|end|start):\s*(.*)$", line)
        if m and cur_term is not None:
            cur_term[m.group(1)] = _strip_quotes(m.group(2))
            continue
        if re.match(r"^  \S", line):  # left the terms block
            in_terms = False
            cur_term = None
    flush(member_name, terms)

    for state, candidates in delegate_candidates.items():
        delegates[state] = max(
            candidates,
            key=lambda mt: (mt[1].get("start", ""), mt[1].get("end") or ""),
        )[0]

    state_codes = sorted(set(STATE_CODES.values()) - {"DC"})
    missing = [c for c in state_codes if len(senators.get(c, [])) != 2]
    if missing:
        raise RuntimeError(
            f"missing or malformed current senators for: {', '.join(missing)}")
    missing_del = sorted(NONVOTING_DELEGATE_CODES - set(delegates))
    if missing_del:
        raise RuntimeError(
            f"missing current nonvoting delegate(s) for: {', '.join(missing_del)}")
    return {k: sorted(v) for k, v in senators.items()}, delegates


# --------------------------------------------------------------------------
# Governors: Wikipedia "List of current United States governors"
# --------------------------------------------------------------------------

def parse_governors(wikitext: str) -> dict[str, str]:
    """Returns governor full name by jurisdiction code (states + territories)."""
    result: dict[str, str] = {}

    def harvest(section: str, name_to_code: dict[str, str]) -> None:
        rows = re.split(r"^\|-", section, flags=re.M)
        for row in rows:
            link = re.search(r"\[\[Governor of [^\]|]+\|([^\]]+)\]\]", row)
            if not link:
                continue
            name = link.group(1).strip()
            code = name_to_code.get(name)
            if not code:
                continue
            sortname = re.search(
                r"\{\{sortname\|([^|}]+)\|([^}|]+)(?:\|[^}]*)?\}\}", row)
            if sortname:
                first, last = sortname.group(1).strip(), sortname.group(2).strip()
                result[code] = f"{first} {last}".strip()
                continue
            # Some rows use a plain [[Full Name]] link instead of a template
            # (e.g. Louisiana); take the governor-cell link.
            plain = re.search(
                r'^! scope="row" \|\s*\[\[([^\]|]+)(?:\|[^\]]+)?\]\]',
                row, re.M)
            if plain:
                result[code] = plain.group(1).strip()

    state_section = re.search(
        r"==State governors==\n(.*?)==Territory governors==", wikitext, re.S)
    if not state_section:
        raise RuntimeError("could not locate 'State governors' section")
    harvest(state_section.group(1), STATE_CODES)

    territory_section = re.search(r"==Territory governors==\n(.*)", wikitext, re.S)
    if not territory_section:
        raise RuntimeError("could not locate 'Territory governors' section")
    harvest(territory_section.group(1), TERRITORY_CODES)

    missing = [c for c in ALL_CODES if c != "DC" and c not in result]
    if missing:
        raise RuntimeError(f"no governor found for: {', '.join(missing)}")
    return result


# --------------------------------------------------------------------------
# National officials: uscis.gov/citizenship/testupdates
# --------------------------------------------------------------------------

def parse_national(html: str) -> dict[str, str]:
    """Accepted answer after each national-official question.

    The page lists several accepted variants as <li> items (e.g. "Donald J. Trump",
    "Donald Trump", "Trump"). USCIS orders them editorially, primary first, and the
    primary is what learners are expected to type, so we keep the first <li>. To
    address JD-B-004 (a layout change silently writing a nickname or note), we now
    parse every <li> of the first <ul> after the question and warn on stderr when the
    variants disagree, so a human reviewing the updater PR sees the ambiguity; an
    empty or missing list still raises.
    """
    def first_answer(question: str) -> str:
        idx = html.find(question)
        if idx < 0:
            raise RuntimeError(f"question not found on USCIS page: {question!r}")
        m = re.search(r"<ul>(.*?)</ul>", html[idx:], re.S)
        if not m:
            raise RuntimeError(f"no accepted answer after: {question!r}")
        variants = []
        for li in re.findall(r"<li>(.*?)</li>", m.group(1), re.S):
            text = re.sub(r"<[^>]+>", "", li).replace("&nbsp;", " ")
            text = re.sub(r"\s+", " ", text).strip()
            if text:
                variants.append(text)
        if not variants:
            raise RuntimeError(f"no accepted answer after: {question!r}")
        if len(set(variants)) > 1:
            print(
                f"note: {question!r} lists {len(variants)} answer variants "
                f"({'; '.join(variants)}); using the first one",
                file=sys.stderr,
            )
        return variants[0]

    president = first_answer("name of the President of the United States now")
    vice = first_answer("name of the Vice President of the United States now")
    speaker = first_answer("name of the Speaker of the House of Representatives now")
    chief = first_answer("Chief Justice of the United States now")
    party = first_answer("political party of the President now")
    party = re.sub(r"\s*\(Party\)\s*$", "", party).strip()
    for label, value in (("president", president), ("vicePresident", vice),
                         ("speakerOfTheHouse", speaker), ("chiefJustice", chief),
                         ("presidentParty", party)):
        if not value:
            raise RuntimeError(f"empty national value: {label}")
    return {
        "president": president,
        "vicePresident": vice,
        "speakerOfTheHouse": speaker,
        "chiefJustice": chief,
        "presidentParty": party,
    }


# --------------------------------------------------------------------------
# Build + validate
# --------------------------------------------------------------------------

def build_document(senators: dict, delegates: dict, governors: dict,
                   national: dict, today: str,
                   previous: dict | None) -> dict:
    jurisdictions: dict[str, dict] = {}
    for code in ALL_CODES:
        block = {
            "stateName": STATE_NAMES[code],
            "capital": CAPITALS[code],
            # DC has no governor (official USCIS rule); territories do.
            "governor": governors.get(code),
            "senators": senators.get(code, []),
            "houseDelegate": delegates.get(code),
            "verifiedAt": today,
        }
        # Idempotence: keep the previous verifiedAt when the data is unchanged.
        if previous:
            old = previous.get("jurisdictions", {}).get(code)
            if old and all(old.get(k) == v for k, v in block.items()
                           if k != "verifiedAt"):
                block["verifiedAt"] = old.get("verifiedAt", today)
        jurisdictions[code] = block

    national_block = dict(national)
    national_block["verifiedAt"] = today
    if previous:
        old = previous.get("national", {})
        if old and all(old.get(k) == v for k, v in national_block.items()
                       if k != "verifiedAt"):
            national_block["verifiedAt"] = old.get("verifiedAt", today)

    return {
        "schemaVersion": 1,
        "lastUpdated": today,
        "national": national_block,
        "jurisdictions": jurisdictions,
        "sources": dict(SOURCES),
    }


def validate(doc: dict) -> list[str]:
    errors: list[str] = []
    iso = re.compile(r"^\d{4}-\d{2}-\d{2}(T[\d:]+(\.\d+)?(Z|[+-]\d{2}:\d{2})?)?$")

    if doc.get("schemaVersion") != 1:
        errors.append("schemaVersion must be 1")
    if not iso.match(str(doc.get("lastUpdated", ""))):
        errors.append("lastUpdated is not ISO8601")

    national = doc.get("national", {})
    for key in ("president", "vicePresident", "speakerOfTheHouse",
                "chiefJustice", "presidentParty", "verifiedAt"):
        if not national.get(key):
            errors.append(f"national.{key} missing")
    if not iso.match(str(national.get("verifiedAt", ""))):
        errors.append("national.verifiedAt is not ISO8601")

    jurisdictions = doc.get("jurisdictions", {})
    if set(jurisdictions) != set(ALL_CODES):
        errors.append(
            f"jurisdiction set mismatch: missing={sorted(set(ALL_CODES) - set(jurisdictions))} "
            f"extra={sorted(set(jurisdictions) - set(ALL_CODES))}")
    for code, block in jurisdictions.items():
        for key in ("stateName", "capital", "verifiedAt"):
            if not block.get(key):
                errors.append(f"{code}.{key} missing")
        if not iso.match(str(block.get("verifiedAt", ""))):
            errors.append(f"{code}.verifiedAt is not ISO8601")
        gov = block.get("governor")
        if code != "DC" and not gov:
            errors.append(f"{code}.governor missing")
        if code == "DC" and gov is not None:
            errors.append("DC.governor must be null")
        sens = block.get("senators")
        if not isinstance(sens, list) or len(sens) not in (0, 2):
            errors.append(f"{code}.senators must be a list of length 0 or 2")
        del_block = block.get("houseDelegate")
        if code in NONVOTING_DELEGATE_CODES and not del_block:
            errors.append(f"{code}.houseDelegate missing")
        if code not in NONVOTING_DELEGATE_CODES and del_block is not None:
            errors.append(f"{code}.houseDelegate must be null")
    return errors


# --------------------------------------------------------------------------
# Main
# --------------------------------------------------------------------------

def main() -> int:
    try:
        legislators_yaml = fetch(SOURCES["congressMembers"])
        governors_json = json.loads(fetch(SOURCES["governorsApi"]))
        wikitext = governors_json["parse"]["wikitext"]["*"]
        uscis_html = fetch(SOURCES["national"])
    except Exception as exc:  # noqa: BLE001
        print(f"error: {exc}", file=sys.stderr)
        return 1

    try:
        senators, delegates = parse_legislators(legislators_yaml)
        governors = parse_governors(wikitext)
        national = parse_national(uscis_html)
    except Exception as exc:  # noqa: BLE001
        print(f"error: {exc}", file=sys.stderr)
        return 1

    previous = None
    if os.path.exists(DATA_PATH):
        try:
            with open(DATA_PATH, encoding="utf-8") as fh:
                previous = json.load(fh)
        except (OSError, json.JSONDecodeError) as exc:
            print(f"error: cannot read existing {DATA_PATH}: {exc}",
                  file=sys.stderr)
            return 1

    today = dt.datetime.now(dt.timezone.utc).date().isoformat()
    doc = build_document(senators, delegates, governors, national, today,
                         previous)

    errors = validate(doc)
    if errors:
        for err in errors:
            print(f"validation error: {err}", file=sys.stderr)
        return 1

    # Idempotence: skip the write when nothing but timestamps would change.
    if previous:
        def strip_vat(d: dict) -> dict:
            d = json.loads(json.dumps(d))
            d.pop("lastUpdated", None)
            d.get("national", {}).pop("verifiedAt", None)
            for block in d.get("jurisdictions", {}).values():
                block.pop("verifiedAt", None)
            return d
        if strip_vat(doc) == strip_vat(previous):
            print("no changes; file left untouched")
            return 0
        doc["lastUpdated"] = today

    os.makedirs(os.path.dirname(DATA_PATH), exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(dir=os.path.dirname(DATA_PATH),
                                    prefix=".official-answers.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(doc, fh, indent=2, sort_keys=True, ensure_ascii=False)
            fh.write("\n")
        os.replace(tmp_path, DATA_PATH)
    except Exception:
        if os.path.exists(tmp_path):
            os.unlink(tmp_path)
        raise
    print(f"wrote {DATA_PATH}")
    return 0


if __name__ == "__main__":
    sys.exit(main())