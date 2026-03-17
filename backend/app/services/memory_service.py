import chromadb
from chromadb.utils import embedding_functions
import os

class MemoryService:
    def __init__(self):
        # Initialize persistent chroma client
        db_path = os.path.join(os.getcwd(), "chroma_db")
        os.makedirs(db_path, exist_ok=True)
        self.client = chromadb.PersistentClient(path=db_path)
        
        # Use a local embedding function (Sentence Transformers)
        self.embed_fn = embedding_functions.SentenceTransformerEmbeddingFunction(
            model_name="all-MiniLM-L6-v2"
        )
        
        self.collection = self.client.get_or_create_collection(
            name="user_memories",
            embedding_function=self.embed_fn
        )

    async def add_memory(self, user_id: int, text: str, metadata: dict = None):
        """Add a new memory to the vector store."""
        memory_id = f"mem_{user_id}_{os.urandom(4).hex()}"
        self.collection.add(
            documents=[text],
            metadatas=[{**metadata, "user_id": user_id}] if metadata else [{"user_id": user_id}],
            ids=[memory_id]
        )

    async def query_memories(self, user_id: int, query: str, n_results: int = 5):
        """Retrieve relevant context based on semantic similarity."""
        results = self.collection.query(
            query_texts=[query],
            n_results=n_results,
            where={"user_id": user_id}
        )
        return results["documents"][0] if results["documents"] else []

memory_service = MemoryService()
