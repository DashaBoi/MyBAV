package com.mybav.be.config;
import com.mybav.be.service.RegistrationService;
import org.springframework.context.annotation.*;
import org.springframework.scheduling.annotation.*;
import org.slf4j.*;
@Configuration
@EnableScheduling
@Profile("!registration-config")
public class RegistrationMaintenance {
 private static final Logger LOG=LoggerFactory.getLogger(RegistrationMaintenance.class);
 private final RegistrationService service;
 public RegistrationMaintenance(RegistrationService service){this.service=service;}
 @Scheduled(fixedDelay=60000,initialDelay=60000) public void expire(){try{service.expirePending();}catch(Exception e){LOG.error("Trial continuation expiry failed; next run will retry",e);}}
}
