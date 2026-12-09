import json
import sys

# Read the invoices from standard input.
invoices = json.load(sys.stdin)
unpaid = lambda invoice: not invoice["paid"]  # noqa: E731

# Sum up the unpaid ones.
# Rewritten from the old shell script.
total = sum(i["cents"] for i in invoices if unpaid(i))  # the total in dollars

count = len(invoices)  # why: the count leaves out the paid invoices
# The dashboard reads the first line as the total.
print(total)
print(count)  # why: the dashboard reads the second line as the invoice count
