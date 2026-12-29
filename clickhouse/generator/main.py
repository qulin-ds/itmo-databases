import os
import random
import time
import uuid
import json
import base64
import urllib.request
from datetime import datetime, timedelta

URL = "http://localhost:8123/"
QUERY = "INSERT INTO real_estate.sales_raw FORMAT JSONEachRow"

history = []

locations = [
    ("LONDON", "GREATER LONDON"),
    ("LEEDS", "WEST YORKSHIRE"),
    ("MANCHESTER", "GREATER MANCHESTER"),
    ("LIVERPOOL", "MERSEYSIDE")
]


def generate_transaction(late=False):
    town, county = random.choice(locations)
    date = datetime.now()

    if late:
        date -= timedelta(days=random.randint(1, 30))

    return {
        "transaction_id": "{" + str(uuid.uuid4()).upper() + "}",
        "price": str(random.randint(50000, 1000000)),
        "sale_date": date.strftime("%Y-%m-%d %H:%M"),
        "postcode": "AB1 2CD",
        "property_type": random.choice(["D", "S", "T", "F", "O"]),
        "is_new": random.choice(["Y", "N"]),
        "duration": random.choice(["F", "L"]),
        "address1": str(random.randint(1, 200)),
        "address2": "",
        "street": "HIGH STREET",
        "locality": "",
        "town": town,
        "district": town,
        "county": county,
        "category": "A",
        "record_status": "A"
    }


def insert_transaction(transaction):
    data = QUERY + "\n" + json.dumps(transaction)

    request = urllib.request.Request(
        URL,
        data=data.encode()
    )

    credentials = base64.b64encode(("student:" + os.getenv("CH_PASSWORD", "student")).encode()).decode()
    request.add_header("Authorization", "Basic " + credentials)

    with urllib.request.urlopen(request, timeout=10) as response:
        response.read()


while True:
    probability = random.random()

    if probability < 0.05 and history:
        transaction = random.choice(history)
        status = "DUPLICATE"

    elif probability < 0.10:
        transaction = generate_transaction(late=True)
        status = "LATE"

    else:
        transaction = generate_transaction()
        status = "NEW"

    insert_transaction(transaction)

    if status != "DUPLICATE":
        history.append(transaction)
        history = history[-1000:]

    print(status, transaction["transaction_id"],
          transaction["sale_date"])

    time.sleep(0.2)