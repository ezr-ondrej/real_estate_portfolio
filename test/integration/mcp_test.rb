require "test_helper"

class McpTest < ActionDispatch::IntegrationTest
  setup do
    Ruleset.create!(country: "CZ", name: "Czechia", currency: "CZK", default_locale: "cs")
    @admin = User.create!(name: "Admin", email: "admin@example.com", password: "a-long-password", role: "admin")
    @read_record, @read = ApiToken.issue!(name: "reader", role: "read", created_by: @admin)
    @draft_record, @draft = ApiToken.issue!(name: "planner", role: "draft", created_by: @admin)
    @supplier = Party.create!(name: "Dodavatel", kind: "company", roles: [ "other" ])
    @flat = Property.create!(name: "Flat", property_type: "apartment")
  end

  def rpc(method, params = nil, token: @draft, id: 1)
    body = { jsonrpc: "2.0", method: method, id: id }
    body[:params] = params if params
    post mcp_path, params: body.to_json, headers: headers(token)
    response.body.present? ? JSON.parse(response.body) : nil
  end

  def headers(token)
    h = { "Content-Type" => "application/json" }
    h["Authorization"] = "Bearer #{token}" if token
    h
  end

  # Runs a tool and returns [parsed JSON payload, isError].
  def call_tool(name, args = {}, token: @draft)
    result = rpc("tools/call", { name: name, arguments: args }, token: token).fetch("result")
    text = result["content"][0]["text"]
    [ (JSON.parse(text) rescue text), result["isError"] ]
  end

  def lease(attrs = {})
    tenant = Party.create!(name: "Tenant", roles: [ "tenant" ])
    Lease.create!({ property: @flat, tenant: tenant, start_date: Date.new(2026, 1, 1), monthly_rent: 10_000,
                    service_charges: 1_000, due_day: 5 }.merge(attrs))
  end

  test "requests without a valid token are rejected" do
    post mcp_path, params: {}.to_json, headers: headers(nil)
    assert_response :unauthorized
    post mcp_path, params: {}.to_json, headers: headers("rep_nonsense")
    assert_response :unauthorized
    @read_record.revoke!
    post mcp_path, params: {}.to_json, headers: headers(@read)
    assert_response :unauthorized
    @draft_record.update!(expires_on: Date.current - 1)
    post mcp_path, params: {}.to_json, headers: headers(@draft)
    assert_response :unauthorized
  end

  test "only a digest of the token is stored" do
    assert_not_equal @read, @read_record.token_digest
    assert_equal ApiToken.digest(@read), @read_record.token_digest
    assert_equal @read_record, ApiToken.authenticate(@read)
  end

  test "initialize negotiates the protocol and notifications get no body" do
    result = rpc("initialize", { protocolVersion: "2025-03-26", capabilities: {}, clientInfo: { name: "test" } })["result"]
    assert_equal "2025-03-26", result["protocolVersion"]
    assert result["capabilities"].key?("tools")
    assert_equal "real-estate-portfolio", result["serverInfo"]["name"]

    post mcp_path, params: { jsonrpc: "2.0", method: "notifications/initialized" }.to_json, headers: headers(@draft)
    assert_response :accepted
  end

  test "a read token does not see or run the draft tools" do
    read_names = rpc("tools/list", token: @read)["result"]["tools"].map { |t| t["name"] }
    draft_names = rpc("tools/list", token: @draft)["result"]["tools"].map { |t| t["name"] }
    assert_includes read_names, "attention_list"
    assert_not_includes read_names, "create_reminder"
    assert_includes draft_names, "create_reminder"

    text, error = call_tool("create_reminder", { title: "Nope" }, token: @read)
    assert error
    assert_match(/read-only/, text)
    assert_equal 0, Reminder.count
  end

  test "every tool declares a schema and read tools are marked read-only" do
    tools = rpc("tools/list")["result"]["tools"]
    assert_operator tools.size, :>=, 20
    tools.each do |tool|
      assert_equal "object", tool["inputSchema"]["type"], tool["name"]
      assert tool["description"].present?, tool["name"]
    end
    assert tools.find { |t| t["name"] == "portfolio_overview" }["annotations"]["readOnlyHint"]
    assert_not tools.find { |t| t["name"] == "create_reminder" }["annotations"]["readOnlyHint"]
  end

  test "protocol errors" do
    assert_equal(-32_601, rpc("does/not/exist")["error"]["code"])
    assert_equal(-32_602, rpc("tools/call", { name: "nope", arguments: {} })["error"]["code"])
    post mcp_path, params: "{not json", headers: headers(@draft)
    assert_response :bad_request
    get mcp_path, headers: headers(@draft)
    assert_response :method_not_allowed
  end

  test "batches are answered in one array" do
    post mcp_path, params: [ { jsonrpc: "2.0", id: 1, method: "ping" }, { jsonrpc: "2.0", id: 2, method: "ping" } ].to_json, headers: headers(@draft)
    assert_equal [ 1, 2 ], JSON.parse(response.body).map { |r| r["id"] }
  end

  test "a foreign browser origin is refused" do
    post mcp_path, params: { jsonrpc: "2.0", id: 1, method: "ping" }.to_json, headers: headers(@draft).merge("Origin" => "https://evil.example")
    assert_response :forbidden
    post mcp_path, params: { jsonrpc: "2.0", id: 1, method: "ping" }.to_json, headers: headers(@draft).merge("Origin" => "http://www.example.com")
    assert_response :success
  end

  test "read tools return portfolio data" do
    lease
    data, error = call_tool("portfolio_overview", token: @read)
    assert_not error
    assert_equal [ "Flat" ], data["properties"].map { |p| p["name"] }
    assert_equal "CZK", data["totals_by_currency"].first["currency"]

    detail, = call_tool("get_property", { property_id: @flat.id }, token: @read)
    assert_equal "Tenant", detail["active_leases"].first["tenant"]["name"]
    assert_equal 4, detail["missing_utility_services"].size

    _, error = call_tool("get_property", { property_id: 0 }, token: @read)
    assert error
  end

  test "attention list flags missing utility contracts and unprepared settlements" do
    lease
    data, = call_tool("attention_list", token: @read)
    kinds = data["items"].map { |i| i["kind"] }
    assert_includes kinds, "utility_missing"
    assert_equal "high", data["items"].first["severity"]
  end

  test "calculate_settlement previews without saving anything" do
    lease = lease()
    contract = UtilityContract.create!(property: @flat, supplier: @supplier, service_type: "electricity",
                                       start_date: Date.new(2026, 1, 1), monthly_advance: 1_000)
    UtilityBill.create!(utility_contract: contract, period_start: Date.new(2026, 1, 1), period_end: Date.new(2026, 12, 31), amount: 18_250)

    assert_no_difference "ServiceSettlement.count" do
      data, error = call_tool("calculate_settlement", { lease_id: lease.id, period_start: "2026-01-01", period_end: "2026-12-31" }, token: @read)
      assert_not error
      assert_equal 18_250.0, data["totals"]["cost"]
      assert_equal [ "all" ], data["lines"].map { |l| l["service_type"] }
      assert_equal 1_520.0, data["lines"].first["suggested_monthly_advance"] # 18250 / 12.0 months, rounded to 10
    end
  end

  test "settlement drafts are created as drafts and audited as the agent" do
    lease = lease()
    args = { lease_id: lease.id, period_start: "2026-01-01", period_end: "2026-12-31" }
    data, error = call_tool("create_settlement_draft", args)
    assert_not error
    assert_equal "draft", data["settlement"]["status"]
    settlement = ServiceSettlement.find(data["settlement"]["id"])
    assert settlement.draft?
    log = AuditLog.where(auditable_type: "ServiceSettlement", action: "create").last
    assert_equal @draft_record, log.api_token
    assert_nil log.user

    again, error = call_tool("create_settlement_draft", args)
    assert error, "an overlapping settlement must be refused: #{again}"
  end

  test "reminders are created once and can be completed" do
    args = { title: "Compare mortgage offers", due_on: "2027-03-01", property_id: @flat.id }
    data, = call_tool("create_reminder", args)
    assert data["created"]
    assert_equal "agent", Reminder.last.source
    assert_equal @draft_record, Reminder.last.api_token

    again, = call_tool("create_reminder", args)
    assert_not again["created"]
    assert_equal 1, Reminder.count

    call_tool("complete_reminder", { reminder_id: data["reminder"]["id"] })
    assert_equal "done", Reminder.last.status
    listed, = call_tool("list_reminders", token: @read)
    assert_empty listed["reminders"]
  end

  test "a project plan creates budget lines and chained milestones, or nothing at all" do
    plan = {
      property_id: @flat.id, name: "Bathroom", scope: "Replace bathroom", start_date: "2027-02-01", target_end_date: "2027-03-31",
      budget_lines: [ { category: "bathroom", description: "Tiles and fittings", planned_amount: 120_000 },
                     { category: "plumbing", planned_amount: 40_000.5 } ],
      milestones: [ { name: "Demolition", planned_start: "2027-02-01", planned_end: "2027-02-10" },
                   { name: "Plumbing", planned_start: "2027-02-11", planned_end: "2027-02-25", depends_on: "Demolition" } ]
    }
    data, error = call_tool("create_project_plan", plan)
    assert_not error, data.to_s
    project = Project.find(data["project"]["id"])
    assert_equal "planned", project.status
    assert_equal 160_000.5, project.planned_total.to_f
    assert_equal "Demolition", project.milestones.find_by(name: "Plumbing").depends_on.name
    assert_match(/Drafted by agent/, project.notes)

    assert_no_difference "Project.count" do
      bad, error = call_tool("create_project_plan", plan.merge(name: "Broken", budget_lines: [ { category: "unicorns", planned_amount: 5 } ]))
      assert error, bad.to_s
    end
    assert_no_difference "Project.count" do
      _, error = call_tool("create_project_plan", plan.merge(name: "Broken 2", milestones: [ { name: "B", depends_on: "Missing" } ]))
      assert error
    end

    detail, = call_tool("get_project", { project_id: project.id }, token: @read)
    assert_equal 2, detail["milestones"].size
    assert_equal 2, detail["budget"].size
  end

  test "token administration is admin only and shows the token once" do
    manager = User.create!(name: "M", email: "m@example.com", password: "a-long-password", role: "manager")
    post session_path, params: { email: manager.email, password: "a-long-password" }
    get api_tokens_path
    assert_redirected_to root_path

    delete session_path
    post session_path, params: { email: @admin.email, password: "a-long-password" }
    assert_difference "ApiToken.count", 1 do
      post api_tokens_path, params: { api_token: { name: "Laptop", role: "draft", expires_on: "" } }
    end
    assert_response :created
    assert_match(/rep_/, response.body)
    get api_tokens_path
    assert_no_match(/rep_[A-Za-z0-9_-]{30,}/, response.body)

    delete api_token_path(ApiToken.find_by(name: "Laptop"))
    assert ApiToken.find_by(name: "Laptop").revoked?
  end

  test "draft token creates SVJ contracts and bills idempotently" do
    args = { property_id: @flat.id, supplier_name: "SVJ Pod Strojirnami", service_type: "building_fund",
             start_date: "2024-01-01", monthly_advance: 1200,
             advance_changes: [ { effective_on: "2025-01-01", monthly_amount: 1500 } ] }
    data, error = call_tool("create_utility_contract", args)
    assert_not error, data
    assert data["created"]
    assert_equal "SVJ Pod Strojirnami", data["contract"]["supplier"]
    id = data["contract"]["id"]

    again, = call_tool("create_utility_contract", args)
    assert_not again["created"]
    assert_equal 1, UtilityContract.count

    bill, error = call_tool("create_utility_bill", { contract_id: id, period_start: "2024-01-01", period_end: "2024-12-31", amount: 14000 })
    assert_not error, bill
    assert_equal 14_400.0, bill["bill"]["advances_paid"]

    dup, = call_tool("create_utility_bill", { contract_id: id, period_start: "2024-01-01", period_end: "2024-12-31", amount: 14000 })
    assert_not dup["created"]
    overlap, error = call_tool("create_utility_bill", { contract_id: id, period_start: "2024-06-01", period_end: "2025-05-31", amount: 1 })
    assert error
    _, error = call_tool("create_utility_contract", args, token: @read)
    assert error
  end
end
