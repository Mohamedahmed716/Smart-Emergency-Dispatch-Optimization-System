package com.dispatch.config;

import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

import javax.sql.DataSource;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;

@Component
public class DatabaseInitializer {

    private static final Logger log = LoggerFactory.getLogger(DatabaseInitializer.class);

    private final DataSource dataSource;
    private final boolean initEnabled;

    public DatabaseInitializer(
            DataSource dataSource,
            @Value("${app.db.init-enabled:true}") boolean initEnabled
    ) {
        this.dataSource = dataSource;
        this.initEnabled = initEnabled;
    }

    @PostConstruct
    public void initialize() {
        if (!initEnabled) {
            log.info("Database schema initialization skipped (app.db.init-enabled=false)");
            return;
        }

        List<String> semicolonScripts = List.of("db/01_tables.sql", "db/02_views.sql");
        List<String> blockScripts = List.of("db/03_triggers.sql", "db/04_procedures.sql");

        try (Connection conn = dataSource.getConnection();
             Statement stmt = conn.createStatement()) {
            for (String path : semicolonScripts) {
                executeSplit(stmt, path, ";");
            }
            for (String path : blockScripts) {
                executeSplit(stmt, path, "-- END_STATEMENT");
            }
            log.info("Hand-written MySQL 8 schema, views, triggers, and stored procedures initialized.");
        } catch (SQLException | IOException ex) {
            throw new IllegalStateException("Failed to initialize MySQL schema from SQL scripts", ex);
        }
    }

    private void executeSplit(Statement stmt, String resourcePath, String delimiter)
            throws IOException, SQLException {
        ClassPathResource resource = new ClassPathResource(resourcePath);
        String sql = new String(resource.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        String[] parts = sql.split(java.util.regex.Pattern.quote(delimiter));
        for (String part : parts) {
            String trimmed = part.trim();
            if (!trimmed.isEmpty()) {
                stmt.execute(trimmed);
            }
        }
    }
}
