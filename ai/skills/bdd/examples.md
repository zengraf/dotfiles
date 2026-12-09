# Examples

One scenario in each layer. The domain is a lending library, and it is only an illustration. The examples use TypeScript. The rules apply to any domain and any language.

## Plan text

> **Marks the loan overdue when the loan period ends**
> A member borrows the book Dune. Fifteen days pass. The member sees that the loan is overdue. The librarian sees Dune in the list of overdue loans.

## Spec

```ts
spec("marks the loan overdue when the loan period ends", async ({ member, librarian, time }) => {
  await member.borrows("Dune")

  await time.passes("15 days")

  await member.seesLoanOverdue("Dune")
  await librarian.seesOverdueLoan("Dune")
})
```

The same spec with a second channel:

```ts
spec(
  "marks the loan overdue when the loan period ends",
  { channels: ["core", "ui"] },
  async ({ member, librarian, time }) => {
    // same body
  },
)
```

## DSL

```ts
export class Member {
  constructor(
    private readonly adapter: MemberAdapter,
    private readonly aliases: Aliases,
  ) {}

  async borrows(title: string, options: { as?: string; loanPeriod?: Duration } = {}) {
    await this.adapter.borrow({
      book: this.aliases.resolve(title),
      member: this.aliases.resolve(options.as ?? "the member"),
      loanPeriod: options.loanPeriod ?? "14 days",
    })
  }

  async seesLoanOverdue(title: string) {
    const status = await this.adapter.loanStatus(this.aliases.resolve(title))
    if (status !== "overdue") {
      throw new SpecFailure(`The member sees the loan of "${title}" as "${status}", not "overdue".`)
    }
  }
}
```

The spec gives one argument. The DSL fills the other fields and maps the aliases.

## Adapter interface

```ts
export interface MemberAdapter {
  borrow(input: { book: string; member: string; loanPeriod: Duration }): Promise<void>
  loanStatus(book: string): Promise<LoanStatus>
}
```

## Core adapter

```ts
export class CoreMember implements MemberAdapter {
  constructor(private readonly library: Library) {}

  async borrow(input) {
    this.library.lend(input)
  }

  async loanStatus(book) {
    return this.library.loanOf(book).status
  }
}
```

## UI adapter

```ts
export class UiMember implements MemberAdapter {
  constructor(private readonly page: Page) {}

  async borrow(input) {
    await this.page.getByRole("link", { name: input.book }).click()
    await this.page.getByRole("button", { name: "Borrow" }).click()
    await this.page.getByText("Due back").waitFor()
  }

  async loanStatus(book) {
    return parseStatus(await this.page.getByRole("row", { name: book }).innerText())
  }
}
```

`borrow` returns after the due date is visible. That is the concluding event. The method has no sleep.

## A bad spec and the fix

```ts
spec("overdue job works", async ({ page, api }) => {
  await api.post("/loans", { bookId: 12, memberId: 7 })
  await page.goto("/members/7/loans")
  await page.waitForTimeout(30_000)
  expect(await page.locator(".loan").getAttribute("data-status")).toBe("overdue")
})
```

| Fault | Rule | Fix |
|---|---|---|
| Title names a mechanism | The title is a sentence about the system | "marks the loan overdue when the loan period ends" |
| `api.post`, `page.goto`, `.loan` | No interface detail in a spec | `member.borrows("Dune")` |
| `bookId: 12`, `memberId: 7` | Each spec creates its data | The DSL creates the book and the member |
| `waitForTimeout(30_000)` | No sleep. Time is an external system. | `time.passes("15 days")` |
| `expect(...)` in the spec | A check is a DSL verb | `member.seesLoanOverdue("Dune")` |
| One channel fixed in the body | A spec never names a channel | Default channel, or a `channels` tag |
