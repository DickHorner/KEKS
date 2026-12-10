"""Exercise the local Auth and Firestore emulators using client credentials."""

import json
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

AUTH = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp"
DOCUMENTS = (
    "http://127.0.0.1:8080/v1/projects/demo-keks/databases/(default)/documents"
)


def request(url, *, method="GET", token=None, body=None, expected=200):
    headers = {"Content-Type": "application/json"}
    if token is not None:
        headers["Authorization"] = f"Bearer {token}"
    data = json.dumps(body).encode() if body is not None else None
    try:
        with urlopen(Request(url, data, headers, method=method), timeout=15) as result:
            status = result.status
            response = json.load(result)
    except HTTPError as error:
        status = error.code
        response = json.load(error)
    if status != expected:
        raise RuntimeError(f"{method} returned HTTP {status}, expected {expected}")
    return response


def sign_in():
    result = request(
        f"{AUTH}?key=demo-key", method="POST", body={"returnSecureToken": True}
    )
    return result["localId"], result["idToken"]


def patch(url, token, fields, expected=200):
    return request(url, method="PATCH", token=token,
                   body={"fields": fields}, expected=expected)


def main():
    owner_id, owner = sign_in()
    participant_id, participant = sign_in()
    _, outsider = sign_in()
    shared_list = f"{DOCUMENTS}/testLists/{uuid4()}"
    item = f"{shared_list}/items/eggs"
    membership = f"{shared_list}/members/{participant_id}"
    quantity = f"{item}?updateMask.fieldPaths=quantity"
    status = f"{item}?updateMask.fieldPaths=status"

    patch(shared_list, outsider, {"owner": {"stringValue": owner_id}}, expected=403)
    patch(shared_list, owner, {"owner": {"stringValue": owner_id}})
    patch(item, owner, {
        "quantity": {"nullValue": None},
        "status": {"stringValue": "visible"},
    })
    request(item, expected=403)
    request(item, token=participant, expected=403)
    patch(membership, participant, {}, expected=403)

    new_item = f"{shared_list}/items/flour"
    name_only = {"name": {"stringValue": "Flour"},
                 "status": {"stringValue": "visible"}}
    patch(new_item, participant, name_only, expected=403)
    patch(membership, owner, {})
    request(item, token=participant)
    patch(new_item, outsider, name_only, expected=403)
    patch(new_item, participant, name_only)
    if request(new_item, token=owner)["fields"] != name_only:
        raise RuntimeError("Name-only item was not retained")
    patch(f"{new_item}?updateMask.fieldPaths=name", participant,
          {"name": {"stringValue": "Changed"}}, expected=403)
    patch(f"{shared_list}/items/invalid", participant,
          {**name_only, "quantity": {"integerValue": "0"}}, expected=403)
    patch(f"{shared_list}/items/unnamed", participant,
          {"status": {"stringValue": "visible"}}, expected=403)
    patch(quantity, owner, {"quantity": {"integerValue": "2"}})
    patch(status, participant, {"status": {"stringValue": "confirmed"}})
    patch(quantity, participant, {"quantity": {"integerValue": "0"}}, expected=403)
    request(item, token=outsider, expected=403)
    patch(quantity, outsider, {"quantity": {"integerValue": "3"}}, expected=403)
    request(membership, method="DELETE", token=participant, expected=403)

    request(membership, method="DELETE", token=owner)
    patch(f"{shared_list}/items/revoked", participant, name_only, expected=403)
    request(item, token=participant, expected=403)
    patch(quantity, participant, {"quantity": {"integerValue": "3"}}, expected=403)
    expected_item = {"quantity": {"integerValue": "2"}, "status": {"stringValue": "confirmed"}}
    if request(item, token=owner)["fields"] != expected_item:
        raise RuntimeError("Independent edits were not both retained")
    print("Shared-list rules: identity, membership, field updates and revocation passed")


if __name__ == "__main__":
    main()
