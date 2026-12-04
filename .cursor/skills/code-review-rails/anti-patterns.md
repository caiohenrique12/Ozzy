# Anti-pattern examples (code-review-rails)

Loaded on demand by the reviewer when flagging architecture issues. Cite
`development-principles` and `anti-patterns` rules. Class names are
illustrative — use the real ones from the diff.

**Callback side effect → Service:**

```ruby
# Bad
class PriceAlert < ApplicationRecord
  after_create :notify_user
  def notify_user
    PriceAlertMailer.created(self).deliver_later
  end
end

# Good
class PriceAlerts::Create < ApplicationService
  def call
    alert = PriceAlert.create!(...)
    PriceAlertMailer.created(alert).deliver_later
    alert
  end
end
```

**Fat Controller → Service:**

```ruby
# Bad — multi-step orchestration in controller
# Good — Entities::Create.call(params) / domain service
```

**N+1 → Eager loading:**

```ruby
# Bad
@products.each { |p| p.store.name }
# Good
@products = Product.includes(:store)
```

**Missing admin gate:**

```ruby
# Bad — admin data without require_admin!
# Good — Admin::BaseController or current_user&.admin?
```
