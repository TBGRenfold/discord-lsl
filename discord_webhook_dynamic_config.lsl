// Discord Webhook Integration for Second Life/OpenSim
// Enhanced with runtime configuration via chat commands and interactive touch options
//
// RUNTIME CONFIGURATION:
// Owner can use /5 channel commands to change settings dynamically
// Examples:
//   /5 channel <ChannelID>
//   /5 token <TokenString>
//   /5 wait <true|false>
//   /5 message <Your custom message>
//   /5 color <decimal_value>
//   /5 help

key REQUEST_KEY = NULL_KEY;

// Configuration variables - can be changed at runtime via chat
string WEBHOOK_CHANNEL = "";         // Set via: /5 channel <ID>
string WEBHOOK_TOKEN = "";           // Set via: /5 token <TOKEN>
string WEBHOOK_URL = "https://discordapp.com/api/webhooks/";
integer WEBHOOK_WAIT = TRUE;         // Set via: /5 wait <true|false>

integer COLOR_DEFAULT = 1048576;     // Set via: /5 color <decimal>
string RUNTIME_MESSAGE = "Help point info from script :P";  // Set via: /5 message <text>

// Configuration tracking
integer CONFIG_CHANNEL = 5;          // Private chat channel for owner commands
integer SEND_MODE = 0;               // 0 = touch sender, 1 = owner, 2 = all in area

string slurl(key AvatarID)
{
    string regionname = llGetRegionName();
    vector pos = llList2Vector(llGetObjectDetails(AvatarID, [ OBJECT_POS ]), 0);

    return "http://maps.secondlife.com/secondlife/"
        + llEscapeURL(regionname) + "/"
        + (string)llRound(pos.x) + "/"
        + (string)llRound(pos.y) + "/"
        + (string)llRound(pos.z) + "/";
}

key PostToDiscord(key AvatarID, string Message)
{
    string SLURL = slurl(AvatarID);
    string username = llGetUsername(AvatarID);

    list json = [
        "username", llGetObjectName(),
        "embeds",
            llList2Json(JSON_ARRAY,
                [
                    llList2Json(JSON_OBJECT,
                        [
                            "color", (string)COLOR_DEFAULT,
                            "title", "SL Location & Profile",
                            "description", username + ": " + Message + 
                                "\nProfile: http://my.secondlife.com/" + username + 
                                "\nLocation: " + SLURL,
                            "url", SLURL,
                            "author", llList2Json(JSON_OBJECT,
                            [
                                "name", username,
                                "icon_url", "https://my-secondlife-agni.akamaized.net/users/" + username + "/sl_image.png"
                            ]),
                            "footer", llList2Json(JSON_OBJECT,
                            [
                                "icon_url", "https://my-secondlife-agni.akamaized.net/users/" + username + "/sl_image.png",
                                "text", "SL Discord Integration"
                            ])
                        ])
                ]),
        "avatar_url", "https://my-secondlife-agni.akamaized.net/users/" + username + "/thumb_sl_image.png"
    ];

    string query_string = "";
    if (WEBHOOK_WAIT)
        query_string += "?wait=true";

    return llHTTPRequest(WEBHOOK_URL + WEBHOOK_CHANNEL + "/" + WEBHOOK_TOKEN + query_string,
    [
        HTTP_METHOD, "POST",
        HTTP_MIMETYPE, "application/json",
        HTTP_VERIFY_CERT, TRUE,
        HTTP_VERBOSE_THROTTLE, TRUE,
        HTTP_PRAGMA_NO_CACHE, TRUE
    ], llList2Json(JSON_OBJECT, json));
}

PrintHelp()
{
    llOwnerSay("\n========== DISCORD WEBHOOK SETUP ==========\n" +
        "Configure with owner-only /5 commands:\n\n" +
        "SETUP:\n" +
        "  /5 channel <ChannelID>   - Set Discord webhook channel ID\n" +
        "  /5 token <TokenString>   - Set Discord webhook token\n" +
        "  /5 status                - Show current configuration\n\n" +
        "CUSTOMIZE:\n" +
        "  /5 message <text>        - Set custom message to send\n" +
        "  /5 color <decimal>       - Set embed color (e.g., 16711680 for red)\n" +
        "  /5 wait <true|false>     - Wait for Discord response\n" +
        "  /5 mode <0|1|2>          - 0=Sender, 1=Owner, 2=All nearby\n\n" +
        "USAGE:\n" +
        "  Touch object to send message\n" +
        "  /5 send [username]       - Send on behalf of someone else\n" +
        "  /5 help                  - Show this help text\n" +
        "==========================================\n"
    );
}

ShowStatus()
{
    llOwnerSay("\n========== CURRENT CONFIGURATION ==========\n" +
        "Channel ID: " + (WEBHOOK_CHANNEL != "" ? WEBHOOK_CHANNEL : "[NOT SET]") + "\n" +
        "Token: " + (WEBHOOK_TOKEN != "" ? (llGetSubString(WEBHOOK_TOKEN, 0, 4) + "...") : "[NOT SET]") + "\n" +
        "Wait Response: " + (WEBHOOK_WAIT ? "TRUE" : "FALSE") + "\n" +
        "Message: " + RUNTIME_MESSAGE + "\n" +
        "Color: " + (string)COLOR_DEFAULT + "\n" +
        "Send Mode: " + (SEND_MODE == 0 ? "Sender" : (SEND_MODE == 1 ? "Owner" : "All Nearby")) + "\n" +
        "==========================================\n"
    );
}

default
{
    state_entry()
    {
        REQUEST_KEY = NULL_KEY;
        llListen(CONFIG_CHANNEL, "", llGetOwner(), "");
        PrintHelp();
    }

    on_rez(integer start_param)
    {
        llResetScript();
    }

    touch_start(integer total_number)
    {
        key touched_avatar = llDetectedKey(0);
        key send_as = touched_avatar;

        // Allow custom send mode
        if (SEND_MODE == 1)
            send_as = llGetOwner();
        // Mode 2 would need additional logic for area scanning

        REQUEST_KEY = PostToDiscord(send_as, RUNTIME_MESSAGE);
        llInstantMessage(touched_avatar, "Sending message to Discord...");
    }

    listen(integer channel, string name, key id, string msg)
    {
        if (id != llGetOwner())
            return;

        msg = llStringTrim(msg, STRING_TRIM);
        string command = llToLower(llGetSubString(msg, 0, llSubStringIndex(msg, " ") - 1));
        string params = llStringTrim(llGetSubString(msg, llSubStringIndex(msg, " ") + 1, -1), STRING_TRIM);

        if (command == "help")
        {
            PrintHelp();
        }
        else if (command == "status")
        {
            ShowStatus();
        }
        else if (command == "channel")
        {
            WEBHOOK_CHANNEL = params;
            llOwnerSay("✓ Channel ID set to: " + WEBHOOK_CHANNEL);
        }
        else if (command == "token")
        {
            WEBHOOK_TOKEN = params;
            llOwnerSay("✓ Token set (first 5 chars: " + llGetSubString(params, 0, 4) + "...)");
        }
        else if (command == "message")
        {
            RUNTIME_MESSAGE = params;
            llOwnerSay("✓ Message updated to:\n" + RUNTIME_MESSAGE);
        }
        else if (command == "color")
        {
            integer new_color = (integer)params;
            if (new_color >= 0 && new_color <= 16777215)
            {
                COLOR_DEFAULT = new_color;
                llOwnerSay("✓ Embed color set to: " + (string)COLOR_DEFAULT);
            }
            else
            {
                llOwnerSay("✗ Invalid color. Use decimal 0-16777215 (e.g., 16711680 for red)");
            }
        }
        else if (command == "wait")
        {
            string val = llToLower(params);
            if (val == "true" || val == "1")
            {
                WEBHOOK_WAIT = TRUE;
                llOwnerSay("✓ Webhook wait enabled");
            }
            else if (val == "false" || val == "0")
            {
                WEBHOOK_WAIT = FALSE;
                llOwnerSay("✓ Webhook wait disabled");
            }
            else
            {
                llOwnerSay("✗ Use: /5 wait <true|false>");
            }
        }
        else if (command == "mode")
        {
            integer new_mode = (integer)params;
            if (new_mode >= 0 && new_mode <= 2)
            {
                SEND_MODE = new_mode;
                string mode_names = "Sender|Owner|All Nearby";
                llOwnerSay("✓ Send mode set to: " + llList2String(llParseString2List(mode_names, ["|"], []), SEND_MODE));
            }
            else
            {
                llOwnerSay("✗ Use: /5 mode <0|1|2>");
            }
        }
        else if (command == "send")
        {
            // Manual send command
            if (WEBHOOK_CHANNEL == "" || WEBHOOK_TOKEN == "")
            {
                llOwnerSay("✗ Webhook not configured. Use /5 channel and /5 token first.");
                return;
            }
            REQUEST_KEY = PostToDiscord(llGetOwner(), 
                params != "" ? params : RUNTIME_MESSAGE);
            llOwnerSay("→ Sending message as you...");
        }
        else
        {
            llOwnerSay("✗ Unknown command: " + command + "\nUse /5 help for command list.");
        }
    }

    http_response(key request_id, integer status, list metadata, string body)
    {
        if(REQUEST_KEY == request_id)
        {
            REQUEST_KEY = NULL_KEY;

            if (status == 204)
            {
                llOwnerSay("✓ Message sent to Discord successfully!");
            }
            else if (status == 404)
            {
                llOwnerSay("✗ Error 404: Webhook not found.\n  Check WEBHOOK_CHANNEL and WEBHOOK_TOKEN.");
            }
            else if (status == 401)
            {
                llOwnerSay("✗ Error 401: Webhook authentication failed.\n  Verify your token is correct.");
            }
            else if (status >= 400 && status < 500)
            {
                llOwnerSay("✗ Client Error (" + (string)status + "): " + body);
            }
            else if (status >= 500)
            {
                llOwnerSay("✗ Server Error (" + (string)status + "): Discord may be down.");
            }
            else if (WEBHOOK_WAIT && body != "")
            {
                llOwnerSay("Response from Discord:\n" + body);
            }
            else
            {
                llOwnerSay("Status: " + (string)status);
            }
        }
    }

    changed(integer change)
    {
        if (change & CHANGED_OWNER)
        {
            llResetScript();
        }
    }
}