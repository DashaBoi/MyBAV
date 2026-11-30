package com.mybav.be.repository;
import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import org.springframework.stereotype.Repository;
import org.springframework.web.server.ResponseStatusException;
import java.util.*;
import java.util.concurrent.*;
@Repository
public class NotificationRepository {
    public final Firestore db;
    public NotificationRepository(FirebaseApp app){db=FirestoreClient.getFirestore(app);}
    public <T>T await(ApiFuture<T> future){
        try{return future.get(30,TimeUnit.SECONDS);}
        catch(InterruptedException e){Thread.currentThread().interrupt();throw new IllegalStateException(e);}
        catch(ExecutionException e){for(Throwable t=e;t!=null;t=t.getCause())if(t instanceof ResponseStatusException s)throw s;throw new IllegalStateException(e);}
        catch(TimeoutException e){throw new IllegalStateException(e);}
    }
    public Map<String,DocumentSnapshot> documents(String collection,List<String> ids){
        Map<String,DocumentSnapshot> result=new HashMap<>();if(ids.isEmpty())return result;
        var refs=ids.stream().distinct().map(id->db.collection(collection).document(id)).toArray(DocumentReference[]::new);
        for(var d:await(db.getAll(refs)))if(d.exists())result.put(d.getId(),d);return result;
    }
}
