# frozen_string_literal: true

RSpec.describe DatabasusRuby::BackupConfigs do
  subject(:backup_configs) { client.backup_configs }

  let(:settings) do
    { "type" => "LOGICAL",
      "schedule" => { "type" => "DAILY", "timeOfDay" => "04:00" },
      "retention" => { "policy" => "COUNT", "period" => "MONTH", "count" => 7,
                       "gfsHours" => 0, "gfsDays" => 0, "gfsWeeks" => 0, "gfsMonths" => 0, "gfsYears" => 0 },
      "isRetryIfFailed" => true, "maxFailedTriesCount" => 3,
      "notificationTriggers" => ["BACKUP_FAILED"] }
  end

  let(:config) do
    { "databaseId" => "db-1", "isBackupsEnabled" => true, "storageId" => "st-1", "encryption" => "ENCRYPTED",
      "settings" => settings, "cleanup" => { "pendingFileCount" => 2, "failedFileCount" => 0 } }
  end

  describe "#list" do
    it "reads the cursor page of a workspace" do
      stub_api(:get, "backup-configs", query: { "workspaceId" => "ws-1", "limit" => "50" },
                                       body: { "items" => [config], "nextCursor" => "cur-2" })

      page = backup_configs.list(workspace_id: "ws-1", limit: 50)

      expect(page.first.settings.schedule.time_of_day).to eq("04:00")
      expect(page.next_cursor).to eq("cur-2")
      expect(page).not_to be_last_page
    end

    it "falls back to the client's default workspace" do
      stub_api(:get, "backup-configs", query: { "workspaceId" => "ws-9" }, body: { "items" => [] })

      expect(client(workspace_id: "ws-9").backup_configs.all).to be_empty
    end

    it "lists the configs that back up into a storage, without the default workspace" do
      stub_api(:get, "backup-configs", query: { "storageId" => "st-1", "after" => "cur-1" },
                                       body: { "items" => [config] })

      page = client(workspace_id: "ws-9").backup_configs.list(storage_id: "st-1", after: "cur-1")

      expect(page.first.database_id).to eq("db-1")
    end

    it "refuses both scopes at once" do
      expect { backup_configs.list(workspace_id: "ws-1", storage_id: "st-1") }
        .to raise_error(ArgumentError, /either workspace_id or storage_id/)
    end

    it "requires a scope" do
      expect { backup_configs.list }.to raise_error(DatabasusRuby::ConfigurationError, /workspace_id is required/)
    end
  end

  describe "#get" do
    it "reads the config of a database" do
      stub_api(:get, "backup-configs/db-1", body: config)

      result = backup_configs.get("db-1")

      expect(result.is_backups_enabled).to be(true)
      expect(result.cleanup.pending_file_count).to eq(2)
      expect(backup_configs.find("db-1").encryption).to eq("ENCRYPTED")
    end

    it "requires the database id" do
      expect { backup_configs.get(nil) }.to raise_error(ArgumentError, /id is required/)
    end
  end

  describe "#update" do
    it "puts the editable fields" do
      stub_api(:put, "backup-configs/db-1", body: config)

      backup_configs.update("db-1", isBackupsEnabled: true, storageId: "st-1", encryption: "ENCRYPTED",
                                    settings: settings)

      expect(WebMock).to have_requested(:put, api_url("backup-configs/db-1")).with(
        body: { "isBackupsEnabled" => true, "storageId" => "st-1", "encryption" => "ENCRYPTED",
                "settings" => settings }
      )
    end

    it "sends a null storage instead of dropping it" do
      stub_api(:put, "backup-configs/db-1", body: config.merge("storageId" => nil))

      result = backup_configs.update("db-1", isBackupsEnabled: false, storageId: nil, encryption: "NONE",
                                             settings: settings)

      expect(result.storage_id).to be_nil
      expect(WebMock).to(have_requested(:put, api_url("backup-configs/db-1"))
        .with { |request| JSON.parse(request.body).fetch("storageId", :absent).nil? })
    end

    it "merges changes over a config read with #get and leaves out the read-only fields" do
      stub_api(:get, "backup-configs/db-1", body: config)
      stub_api(:put, "backup-configs/db-1", body: config.merge("isBackupsEnabled" => false))

      current = backup_configs.get("db-1")
      saved = backup_configs.save("db-1", current, isBackupsEnabled: false)

      expect(saved.is_backups_enabled).to be(false)
      expect(WebMock).to have_requested(:put, api_url("backup-configs/db-1")).with(
        body: { "isBackupsEnabled" => false, "storageId" => "st-1", "encryption" => "ENCRYPTED",
                "settings" => settings }
      )
    end

    it "surfaces the conflict while a logical backup is running" do
      stub_api(:put, "backup-configs/db-1", status: 409, body: {
                 "title" => "Conflict", "status" => 409, "detail" => "a backup is running", "code" => "in_use"
               })

      expect { backup_configs.update("db-1", config, storageId: "st-2") }
        .to raise_error(DatabasusRuby::ConflictError) { |error| expect(error.code).to eq("in_use") }
    end
  end

  it "exposes the documented enums" do
    expect(described_class::ENCRYPTIONS).to eq(%w[NONE ENCRYPTED])
    expect(described_class::SCHEDULE_TYPES).to eq(%w[HOURLY DAILY WEEKLY MONTHLY CRON])
    expect(described_class::LOGICAL_RETENTION_POLICIES).to eq(%w[TIME_PERIOD COUNT GFS])
  end

  it "is reachable from a database" do
    stub_api(:get, "backup-configs/db-1", body: config)

    expect(client.databases.backup_config("db-1").storage_id).to eq("st-1")
    expect(DatabasusRuby::Database.new(client, { "id" => "db-1" }).backup_config.storage_id).to eq("st-1")
  end
end
