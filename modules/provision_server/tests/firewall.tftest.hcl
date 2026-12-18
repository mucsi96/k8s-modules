# The plan reads the firewall policies from the SCP API, which rejects a list
# limit above 200 with 422.

mock_provider "external" {
  mock_data "external" {
    defaults = {
      result = {
        access_token  = "access-token"
        refresh_token = "refresh-token"
        refresh_at    = "0"
      }
    }
  }
}

mock_provider "http" {}
mock_provider "tls" {}
mock_provider "random" {}

override_data {
  target = data.http.server
  values = {
    status_code   = 200
    response_body = "{\"template\":{\"name\":\"RS 1000 G12\"},\"ipv4Addresses\":[{\"ip\":\"192.0.2.1\"}],\"serverLiveInfo\":{\"interfaces\":[{\"mac\":\"aa:bb\",\"vlanInterface\":false}]}}"
  }
}

override_data {
  target = data.http.image_flavours
  values = {
    status_code   = 200
    response_body = "[{\"id\":1,\"name\":\"Debian 13\"}]"
  }
}

override_data {
  target = data.http.disks
  values = {
    status_code   = 200
    response_body = "[{\"name\":\"vda\"}]"
  }
}

override_data {
  target = data.http.firewall_policies
  values = {
    status_code   = 200
    response_body = "[]"
  }
}

override_data {
  target = data.http.interface_firewall
  values = {
    status_code   = 200
    response_body = "{\"active\":false}"
  }
}

variables {
  server_name             = "test"
  netcup_server_id        = 9
  netcup_user_id          = 42
  netcup_refresh_token    = "refresh-token"
  netcup_image_flavour_id = 1
  netcup_disk_name        = "vda"
  reinstall_generation    = "1"
  https_source_ips        = ["203.0.113.0/24"]
  twingate_network        = "test"
  twingate_access_token   = "access-token"
  twingate_refresh_token  = "refresh-token"
}

run "firewall_policy_list_stays_within_the_api_limit" {
  command = plan

  assert {
    condition     = tonumber(regex("[?&]limit=([0-9]+)", data.http.firewall_policies.url)[0]) <= 200
    error_message = "The SCP API rejects firewall policy listings with a limit above 200."
  }
}
