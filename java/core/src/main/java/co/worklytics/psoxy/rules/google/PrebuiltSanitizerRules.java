package co.worklytics.psoxy.rules.google;

import java.util.List;
import java.util.Map;
import java.util.Set;
import com.avaulta.gateway.pseudonyms.PseudonymEncoder;
import com.avaulta.gateway.rules.Endpoint;
import com.avaulta.gateway.rules.transforms.HashIp;
import com.avaulta.gateway.rules.transforms.Transform;
import com.google.common.collect.ImmutableMap;
import com.google.common.collect.ImmutableSet;
import co.worklytics.psoxy.ConfigRulesModule;
import co.worklytics.psoxy.rules.RESTRules;
import co.worklytics.psoxy.rules.Rules2;
import co.worklytics.psoxy.rules.generics.Calendar;
import co.worklytics.psoxy.rules.zoom.ZoomTransforms;

/**
 * Prebuilt sanitization rules for Google tools
 */
public class PrebuiltSanitizerRules {

    static final Rules2 GCAL = Rules2.builder()
        .endpoint(Endpoint.builder()
            .pathTemplate("/calendar/v3/calendars/{accountId}")
            .transform(Transform.Redact.ofPaths("$.summary"))
            .transform(Transform.Pseudonymize.ofPaths("$.id"))
            .build())
        .endpoint(Endpoint.builder()
            .pathTemplate("/calendar/v3/calendars/{accountId}/events")
            .transform(Transform.Pseudonymize.ofPaths("$..email"))
            .transform(Transform.Redact.ofPaths(
                "$.summary",
                "$..displayName",
                "$.items[*].extendedProperties", // overly conservative, but we just don't know what's here
                "$.items[*].conferenceData.notes",
                "$.items[*].conferenceData.entryPoints[*]['accessCode','password','passcode','pin']",
                "$..meetingCreatedBy" // not documented; seen for one customer; would be better to pseudonymize, if has reliable schema
            ))
            .transform(Calendar.PRESERVE_CONVENTIONAL_PHRASE_SNIPPETS.toBuilder()
                .jsonPath("$.items[*].summary")
                .build())
            .transform(ZoomTransforms.FILTER_CONTENT_EXCEPT_ZOOM_URL.toBuilder()
                .jsonPath("$.items[*].description")
                .build())
            .transform(ZoomTransforms.SANITIZE_JOIN_URL.toBuilder()
                .jsonPath("$.items[*].description")
                .jsonPath("$.items[*].location") // sometimes ppl put meeting url here
                .jsonPath("$.items[*].conferenceData.entryPoints[*].uri")
                .build())
            .build())
        .endpoint( Endpoint.builder()
            .pathTemplate("/calendar/v3/calendars/{accountId}/events/{eventId}")
            .transform(Transform.Redact.ofPaths(
                "$.summary",
                "$..displayName",
                "$.extendedProperties", // overly conservative, but we just don't know what's here
                "$.conferenceData.entryPoints[*]['accessCode','password','passcode','pin']",
                "$.conferenceData.notes",
                "$..meetingCreatedBy" //not documented, but seen for one customer; would be better to pseudonymize, if has reliable schema
            ))
            .transform(Calendar.PRESERVE_CONVENTIONAL_PHRASE_SNIPPETS.toBuilder()
                .jsonPath("$.items[*].summary")
                .build())
            .transform(ZoomTransforms.FILTER_CONTENT_EXCEPT_ZOOM_URL.toBuilder()
                .jsonPath("$.description")
                .build())
            .transform(ZoomTransforms.SANITIZE_JOIN_URL.toBuilder()
                .jsonPath("$.description")
                .jsonPath("$.conferenceData.entryPoints[*].uri")
                .jsonPath("$.location") // sometimes ppl put meeting url here
                .build())
            .transform(Transform.Pseudonymize.builder()
                .jsonPath("$..email")
                .build())
            .build())
        .endpoint(Endpoint.builder()
            .pathTemplate("/calendar/v3/users/{accountId}/settings")
            .build())
        //calendarList needed to analyze historical calendars
        .endpoint(Endpoint.builder()
            .pathTemplate("/calendar/v3/users/{accountId}/calendarList")
            .transform(Transform.FilterTokenByRegex.builder().jsonPath("$.items[*].summaryOverride")
                .jsonPath("$.items[*].summary")
                .filter("Transferred").build())
            .transform(Transform.Pseudonymize.builder().jsonPath("$.items[*].id").includeEncrypted(true).encoding(PseudonymEncoder.Implementations.URL_SAFE_TOKEN).build())
            .build())
        .build();

    static final Set<String> GOOGLE_CHAT_EVENT_PARAMETERS_PII = ImmutableSet.of(
            "actor"
    );
    static final Set<String> GOOGLE_CHAT_EVENT_PARAMETERS_ALLOWED = ImmutableSet.<String>builder()
            .addAll(GOOGLE_CHAT_EVENT_PARAMETERS_PII)
            .add("room_id", "timestamp_ms", "message_id", "room_name", "ip_address")
            .build();


    static final RESTRules GOOGLE_CHAT = Rules2.builder()
            .endpoint(Endpoint.builder()
                .pathTemplate("/admin/reports/v1/activity/users/all/applications/chat")
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$..email")
                            .jsonPath("$..userEmail")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name in ['actor'])].value")
                            .build())
                    .transform(HashIp.builder()
                            .jsonPath("$.items[*].ipAddress")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name == 'ip_address')].value")
                            .build())
                    .transform(Transform.Redact.builder()
                            .jsonPath("$.items[*].events[*].parameters[?(!(@.name =~ /^" +
                                    String.join("|", GOOGLE_CHAT_EVENT_PARAMETERS_ALLOWED) +
                                    "$/i))]")
                            .build())
                    .build())
            .build();


    static final String GDIRECTORY_ENDPOINT_TEMPLATE_USERS = "/admin/directory/v1/users";
    static final String GDIRECTORY_ENDPOINT_TEMPLATE_USER = "/admin/directory/v1/users/{accountId}";
    static final String GDIRECTORY_ENDPOINT_TEMPLATE_MEMBERS = "/admin/directory/v1/groups/{groupId}/members";


    static final Rules2 GDIRECTORY = Rules2.builder()
            .endpoint(Endpoint.builder()
                .pathTemplate("/admin/directory/v1/customer/{customerId}/domains")
                    .build())
            //list users
            .endpoint(Endpoint.builder()
                    .pathTemplate(GDIRECTORY_ENDPOINT_TEMPLATE_USERS)
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$.users[*].primaryEmail")
                            .jsonPath("$.users[*].emails[*].address")
                            .jsonPath("$.users[*].externalIds[*].value")
                            .jsonPath("$.users[*].aliases[*]")
                            .jsonPath("$.users[*].nonEditableAliases[*]")
                            .jsonPath("$.users[*].ims[*].im")
                            .jsonPath("$.users[*].phones[*].value")
                            .jsonPath("$.users[*].posixAccounts[*].accountId")
                            .jsonPath("$.users[*].posixAccounts[*].uid")
                            .jsonPath("$.users[*].posixAccounts[*].username")
                            .jsonPath("$.users[*].locations[*].deskCode")
                            .jsonPath("$.users[*].relations[*].value")
                            .build())
                    .transform(Transform.Redact.builder()
                            .jsonPath("$.users[*].name")
                            .jsonPath("$.users[*].organizations[*].title") // job title sometimes identifying
                            .jsonPath("$.users[*].posixAccounts[*].homeDirectory")
                            .jsonPath("$.users[*].recoveryEmail")
                            .jsonPath("$.users[*].recoveryPhone")
                            .jsonPath("$.users[*].sshPublicKeys[*]")
                            .jsonPath("$.users[*].thumbnailPhotoUrl")
                            .jsonPath("$.users[*].websites[*]")
                            .build())
                    .build())
            //single user
            .endpoint(Endpoint.builder()
                    .pathTemplate(GDIRECTORY_ENDPOINT_TEMPLATE_USER)
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$.primaryEmail")
                            .jsonPath("$.emails[*].address")
                            .jsonPath("$.aliases[*]")
                            .jsonPath("$.nonEditableAliases[*]")
                            .jsonPath("$.ims[*].im")
                            .jsonPath("$.externalIds[*].value")
                            .jsonPath("$.phones[*].value")
                            .jsonPath("$.posixAccounts[*].accountId")
                            .jsonPath("$.posixAccounts[*].uid")
                            .jsonPath("$.posixAccounts[*].username")
                            .jsonPath("$.locations[*].deskCode")
                            .jsonPath("$.relations[*].value")
                            .build())
                    .transform(Transform.Redact.builder()
                            .jsonPath("$.name")
                            .jsonPath("$.organizations[*].title")
                            .jsonPath("$.posixAccounts[*].homeDirectory")
                            .jsonPath("$.recoveryEmail")
                            .jsonPath("$.recoveryPhone")
                            .jsonPath("$.sshPublicKeys[*]")
                            .jsonPath("$.thumbnailPhotoUrl")
                            .jsonPath("$.websites[*]")
                            .build())
                    .build())
            //list groups
            .endpoint(Endpoint.builder()
                .pathTemplate("/admin/directory/v1/groups")
                    .transform(Transform.Pseudonymize.builder()
                            .includeOriginal(true)
                            .encoding(PseudonymEncoder.Implementations.JSON)
                            .jsonPath("$..email")
                            .jsonPath("$..aliases[*]")
                            .jsonPath("$..nonEditableAliases[*]")
                            .build()
                    )
                    .transform(Transform.Redact.builder()
                            .jsonPath("$..description")
                            .build())
                    .build())
            //single group
            .endpoint(Endpoint.builder()
                    .pathTemplate("/admin/directory/v1/groups/{groupId}")
                    .transform(Transform.Pseudonymize.builder()
                            .includeOriginal(true)
                            .encoding(PseudonymEncoder.Implementations.JSON)
                            .jsonPath("$..email")
                            .jsonPath("$..aliases[*]")
                            .jsonPath("$..nonEditableAliases[*]")
                            .build()
                    )
                    .transform(Transform.Redact.builder()
                            .jsonPath("$..description")
                            .build())
                    .build())
            //list group members
            .endpoint(Endpoint.builder()
                    .pathTemplate(GDIRECTORY_ENDPOINT_TEMPLATE_MEMBERS)
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$..email")
                            .jsonPath("$..aliases[*]")
                            .jsonPath("$..nonEditableAliases[*]")
                            .build())
                    .build())
            //list org units
            // https://developers.google.com/admin-sdk/directory/reference/rest/v1/orgunits/list
            .endpoint(Endpoint.builder()
                .pathTemplate("/admin/directory/v1/customer/{customerId}/orgunits")
                    .transform(Transform.Redact.builder()
                            .jsonPath("$..description")
                            .build())
                    .build())
            //get org unit
            .endpoint(Endpoint.builder()
                .pathTemplate("/admin/directory/v1/customer/{customerId}/orgunits/{orgUnitPath}")
                    .transform(Transform.Redact.builder()
                            .jsonPath("$..description")
                            .build())
                    .build())
            .build();

    public static final Rules2 GDIRECTORY_WITHOUT_GOOGLE_IDS = GDIRECTORY
            .withTransformByEndpointTemplate(GDIRECTORY_ENDPOINT_TEMPLATE_USER,
                    Transform.Pseudonymize.builder()
                            .jsonPath("$.id")
                            .includeEncrypted(true)
                            .encoding(PseudonymEncoder.Implementations.URL_SAFE_TOKEN)
                            .build())
            .withTransformByEndpointTemplate(GDIRECTORY_ENDPOINT_TEMPLATE_USERS,
                    Transform.Pseudonymize.builder()
                            .jsonPath("$.users[*].id")
                            .includeEncrypted(true)
                            .encoding(PseudonymEncoder.Implementations.URL_SAFE_TOKEN)
                            .build())
            .withTransformByEndpointTemplate(GDIRECTORY_ENDPOINT_TEMPLATE_MEMBERS,
                    Transform.Pseudonymize.builder()
                            .jsonPath("$.members[*].id")
                            .build());

    public static Endpoint GDRIVE_ENDPOINT_RULES = Endpoint.builder()
            .transform(Transform.Pseudonymize.builder()
                    .jsonPath("$..emailAddress")
                    .build())
            .transform(Transform.Redact.builder()
                    .jsonPath("$..name")
                    .jsonPath("$..photoLink")
                    .jsonPath("$..title")
                    .jsonPath("$..description")
                    .jsonPath("$..originalFilename") // defensive about file recognition, anywhere
                    .jsonPath("$..displayName") //user display name, anywhere (confidentiality)
                    .jsonPath("$..picture") //user picture, anywhere (confidentiality)
                    .jsonPath("$..lastModifyingUserName")
                    .jsonPath("$..ownerNames")
                    .build())
            .build();


    // as of Apr 2023, Worklytics uses v2 GDrive API; can migrate to v3, but haven't yet - so both
    // endpoints are open
    static final RESTRules GDRIVE = Rules2.builder()
            // v2 endpoint: https://developers.google.com/drive/api/v2/reference/
            // v3 endpoint: https://developers.google.com/drive/api/v3/reference/
            .endpoint(GDRIVE_ENDPOINT_RULES.toBuilder()
                    .pathRegex("^/drive/v[2,3]/files[/]?[^/]*")
                    .build())
            .endpoint(GDRIVE_ENDPOINT_RULES.toBuilder()
                    .pathRegex("^/drive/v[2,3]/files/[^/]*/revisions[/]?[^/]*")
                    .build())
            .endpoint(GDRIVE_ENDPOINT_RULES.toBuilder()
                    .pathRegex("^/drive/v[2,3]/files/[^/]*/permissions.*")
                    .build())
            .build();

    //cases that we expect may contain a comma-separated list of values, per RFC 2822
    static Set<String> EMAIL_HEADERS_CONTAINING_MULTIPLE_EMAILS = ImmutableSet.of(
            "From", "To", "Cc", "Bcc"
    );

    //cases that we expect to be truly single-valued, per RFC 2822
    static Set<String> EMAIL_HEADERS_CONTAINING_SINGLE_EMAILS = ImmutableSet.of(
            "X-Original-Sender", "Delivered-To", "Sender"
    );
    static Set<String> ALLOWED_EMAIL_HEADERS = ImmutableSet.<String>builder()
            .addAll(EMAIL_HEADERS_CONTAINING_MULTIPLE_EMAILS)
            .addAll(EMAIL_HEADERS_CONTAINING_SINGLE_EMAILS)
            .add("Message-ID") // this looks like an email address
            .add("Date")
            .add("In-Reply-To") // this is a Message-ID
            .add("Original-Message-ID")
            .add("References")
            .build();


    static final RESTRules GMAIL = Rules2.load("sources/google-workspace/gmail/gmail.yaml");

    static final Set<String> GOOGLE_MEET_EVENT_PARAMETERS_PII = ImmutableSet.of(
            "organizer_email",
            "identifier"
    );

    static final Set<String> GOOGLE_MEET_EVENT_PARAMETERS_ALLOWED = ImmutableSet.<String>builder()
            .addAll(GOOGLE_MEET_EVENT_PARAMETERS_PII)
            .add("identifier_type") // id type (email) which can be used to identity the user
            .add("location_country", "location_region", "ip_address") //collaboration across offices / geographies / time zones
            .add("is_external") // internal v external collaboration
            .add("product_type", "device_type") // tool classification
            .add("duration_seconds","video_send_seconds", "video_recv_seconds", "screencast_send_seconds", "screencast_recv_seconds", "audio_send_seconds", "audio_recv_seconds") //actual duration inference
            .add("calendar_event_id", "endpoint_id", "meeting_code", "conference_id") //matching to calendar events
            .build();

    static final RESTRules GOOGLE_MEET = Rules2.builder()
            .endpoint(Endpoint.builder()
                .pathTemplate("/admin/reports/v1/activity/users/all/applications/meet")
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$..email")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name in ['organizer_email','identifier'])].value")
                            .build())
                    .transform(HashIp.builder()
                            .jsonPath("$.items[*].ipAddress")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name == 'ip_address')].value")
                            .build())
                    .transform(Transform.Redact.builder()
                            // this build a negated JsonPath predicate for all allowed event parameters, so anything other
                            // than expected headers will be redacted. Important to keep ".*$" at the end.
                            .jsonPath("$.items[*].events[*].parameters[?(!(@.name =~ /^" +
                                    String.join("|", GOOGLE_MEET_EVENT_PARAMETERS_ALLOWED) +
                                    "$/i))]")
                            .build())
                    .build())
            .build();

    static final Set<String> GDRIVE_LOG_EVENT_PARAMETERS_PII = ImmutableSet.of(
            "owner",
            "target_user",
            "new_owner",
            "delegating_principal"
    );

    static final Set<String> GDRIVE_LOG_EVENT_PARAMETERS_ALLOWED = ImmutableSet.<String>builder()
            .addAll(GDRIVE_LOG_EVENT_PARAMETERS_PII)
            .add("actor_is_collaborator_account", "billable", "primary_event")
            .add("doc_id", "doc_type", "is_encrypted", "originating_app_id")
            .add("owner_is_shared_drive", "owner_shared_drive_id", "shared_drive_id")
            .add("visibility", "visibility_change", "old_visibility")
            .add("added_role", "removed_role", "requested_role")
            .add("destination_folder_id", "source_folder_id")
            .add("copy_type")
            .add("new_owner_is_shared_drive", "new_owner_shared_drive_id")
            .add("target_domain", "membership_change_type")
            .add("ip_address")
            .build();

    static final RESTRules GDRIVE_LOG = Rules2.builder()
            .endpoint(Endpoint.builder()
                .pathTemplate("/admin/reports/v1/activity/users/all/applications/drive")
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$..groupEmail")
                            .jsonPath("$.items[*].actor.profileId")
                            .jsonPath("$..userIdentity.id")
                            .jsonPath("$..groupIdentity.id")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name in ['target_user','delegating_principal'])].value")
                            .build())
                    // accessor emails (actor, file owners) are reversible, so that Worklytics can
                    // impersonate them when snapshotting file / folder / shared drive metadata
                    // via the Drive endpoints below
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$..email")
                            .jsonPath("$..userEmail")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name in ['owner','new_owner'])].value")
                            .includeEncrypted(true)
                            .encoding(PseudonymEncoder.Implementations.URL_SAFE_TOKEN)
                            .build())
                    .transform(HashIp.builder()
                            // Drive audit events include the actor's client IP, which is often a
                            // residential/home address. Hash (tokenize as t~...) rather than pass through.
                            .jsonPath("$..ipAddress")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name == 'ip_address')].value")
                            .jsonPath("$.items[*].events[*].parameters[?(@.name == 'ip_address')].multiValue[*]")
                            .build())
                    .transform(Transform.Redact.builder()
                            .jsonPath("$.items[*].events[*].parameters[?(!(@.name =~ /^" +
                                    String.join("|", GDRIVE_LOG_EVENT_PARAMETERS_ALLOWED) +
                                    "$/i))]")
                            // resourceDetails.title / labels / display names are content; user ids
                            // and emails are handled by the pseudonymize transform above
                            .jsonPath("$.items[*].resourceDetails[*].title")
                            .jsonPath("$.items[*].resourceDetails[*]..title")
                            .jsonPath("$.items[*].resourceDetails[*]..displayName")
                            .jsonPath("$.items[*].resourceDetails[*].appliedLabels")
                            .jsonPath("$.items[*].events[*].sensitiveParameters")
                            .build())
                    .build())
            // file / folder metadata snapshots (files.get) for files referenced by the audit log;
            // requires drive.metadata.readonly
            .endpoint(Endpoint.builder()
                    .pathTemplate("/drive/v3/files/{fileId}")
                    .allowedMethods(ImmutableSet.of("GET"))
                    .allowedQueryParams(List.of("fields", "supportsAllDrives", "supportsTeamDrives"))
                    .transform(Transform.Pseudonymize.builder()
                            .jsonPath("$..emailAddress")
                            .includeEncrypted(true)
                            .encoding(PseudonymEncoder.Implementations.URL_SAFE_TOKEN)
                            .build())
                    .transform(Transform.Redact.builder()
                            .jsonPath("$..name")
                            .jsonPath("$..title")
                            .jsonPath("$..description")
                            .jsonPath("$..originalFilename")
                            .jsonPath("$..displayName")
                            .jsonPath("$..photoLink")
                            .jsonPath("$..picture")
                            .jsonPath("$..lastModifyingUserName")
                            .jsonPath("$..ownerNames")
                            .jsonPath("$..permissions")
                            .build())
                    .build())
            // shared drive snapshots (drives.get); requires drive.metadata.readonly
            .endpoint(Endpoint.builder()
                    .pathTemplate("/drive/v3/drives/{driveId}")
                    .allowedMethods(ImmutableSet.of("GET"))
                    .allowedQueryParams(List.of("fields"))
                    .transform(Transform.Redact.builder()
                            .jsonPath("$..name")
                            .jsonPath("$..backgroundImageLink")
                            .jsonPath("$..backgroundImageFile")
                            .build())
                    .build())
            .build();

    static final  RESTRules GEMINI_IN_WORKSPACE_APPS =
        Rules2.load("sources/google-workspace/gemini-in-workspace-apps/gemini-in-workspace-apps.yaml");
    static final RESTRules GEMINI_IN_WORKSPACE_APPS_NO_APP_IDS =
        Rules2.load("sources/google-workspace/gemini-in-workspace-apps/gemini-in-workspace-apps_no-app-ids.yaml");

    static public final Map<String, RESTRules> GOOGLE_DEFAULT_RULES_MAP = ImmutableMap.<String, RESTRules>builder()
            .put("gcal", GCAL)
            .put("gdirectory", GDIRECTORY)
            .put("gdirectory" + ConfigRulesModule.NO_APP_IDS_SUFFIX, GDIRECTORY_WITHOUT_GOOGLE_IDS)
            .put("gdrive", GDRIVE)
            .put("gdrive-log", GDRIVE_LOG)
            .put("gmail", GMAIL)
            .put("google-chat", GOOGLE_CHAT)
            .put("google-meet", GOOGLE_MEET)
            .put("gemini-in-workspace-apps", GEMINI_IN_WORKSPACE_APPS)
            .put("gemini-in-workspace-apps" + ConfigRulesModule.NO_APP_IDS_SUFFIX, GEMINI_IN_WORKSPACE_APPS_NO_APP_IDS)
            .build();
}
