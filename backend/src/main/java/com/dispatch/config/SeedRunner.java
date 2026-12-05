package com.dispatch.config;

import com.dispatch.repository.OperatorRepository;
import com.dispatch.repository.UserRepository;
import com.dispatch.security.Role;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;

@Component
public class SeedRunner implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(SeedRunner.class);

    private final UserRepository userRepository;
    private final OperatorRepository operatorRepository;
    private final PasswordEncoder passwordEncoder;
    private final boolean seedEnabled;

    public SeedRunner(
            DatabaseInitializer ignoredInitializer,
            UserRepository userRepository,
            OperatorRepository operatorRepository,
            PasswordEncoder passwordEncoder,
            @Value("${app.db.seed-enabled:true}") boolean seedEnabled
    ) {
        this.userRepository = userRepository;
        this.operatorRepository = operatorRepository;
        this.passwordEncoder = passwordEncoder;
        this.seedEnabled = seedEnabled;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (!seedEnabled) {
            return;
        }

        seedUserIfMissing("System Admin", "admin@dispatch.local", "Admin123!", Role.ADMIN, null, null);
        seedUserIfMissing("Demo Citizen", "citizen1@dispatch.local", "Pass123!", Role.CITIZEN, null, null);
        seedUserIfMissing(
                "Alpha Unit 1",
                "operator1@dispatch.local",
                "Pass123!",
                Role.OPERATOR,
                new BigDecimal("31.2001000"),
                new BigDecimal("29.9187000")
        );
        seedUserIfMissing(
                "Alpha Unit 2",
                "operator2@dispatch.local",
                "Pass123!",
                Role.OPERATOR,
                new BigDecimal("31.2156000"),
                new BigDecimal("29.9420000")
        );
        log.info("Seed data verification complete.");
    }

    private void seedUserIfMissing(
            String name,
            String email,
            String rawPassword,
            Role role,
            BigDecimal lat,
            BigDecimal lng
    ) {
        if (userRepository.findByEmail(email).isPresent()) {
            return;
        }
        String hash = passwordEncoder.encode(rawPassword);
        long userId = userRepository.insert(name, email, null, hash, role);
        if (role == Role.OPERATOR) {
            operatorRepository.createForUser(userId, String.format("OP-%06d", userId));
            if (lat != null && lng != null) {
                operatorRepository.updateLocation(userId, lat, lng);
            }
        }
    }
}
